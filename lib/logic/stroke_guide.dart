import 'dart:math' as math;
import 'dart:typed_data';

/// A point on a guide path, in 0 to 1 pad coordinates.
typedef GuidePoint = ({double x, double y});

/// Works out guide paths for tracing from a picture of the letter.
///
/// [alpha] is a square mask of [size] by [size] cells, where a cell above
/// 127 is part of the letter. The letter is thinned to a one-cell-wide
/// centre line, the centre line is cut into pieces between its ends and
/// forks, and the pieces are joined into strokes that a finger can follow.
///
/// Each stroke starts at its leftmost free end, the way Tamil letters are
/// usually begun, and at a fork it carries on along the straightest piece.
/// Strokes come leftmost first. A closed loop with no free end starts at
/// its leftmost point and goes up from there.
///
/// This is worked out from the letter's shape, not from a teacher's
/// stroke order, so it guides the direction of the line rather than
/// teaching the one correct order.
List<List<GuidePoint>> strokeGuide(Uint8List alpha, int size) {
  final grid = List<bool>.generate(alpha.length, (i) => alpha[i] > 127);
  _thin(grid, size);
  final graph = _Graph.fromSkeleton(grid, size);
  graph.pruneSpurs(math.max(3, (size * 0.06).round()));
  final strokes = graph.strokes();
  return [
    for (final s in strokes)
      if (s.length >= math.max(3, size * 0.05))
        [
          for (final p in _smooth(s))
            (x: (p.x + 0.5) / size, y: (p.y + 0.5) / size),
        ],
  ];
}

/// The one-cell-wide centre line of a letter mask: [alpha] is [size] by
/// [size] cells, a cell above 127 being ink.
List<bool> centreLineOf(Uint8List alpha, int size) {
  final grid = List<bool>.generate(alpha.length, (i) => alpha[i] > 127);
  _thin(grid, size);
  return grid;
}

class _P {
  const _P(this.x, this.y);
  final int x;
  final int y;
  @override
  bool operator ==(Object other) => other is _P && other.x == x && other.y == y;
  @override
  int get hashCode => x * 100003 + y;
}

/// Zhang-Suen thinning, in place.
void _thin(List<bool> g, int n) {
  bool at(int x, int y) => x >= 0 && y >= 0 && x < n && y < n && g[y * n + x];
  var changed = true;
  while (changed) {
    changed = false;
    for (final pass in const [0, 1]) {
      final remove = <int>[];
      for (var y = 0; y < n; y++) {
        for (var x = 0; x < n; x++) {
          if (!g[y * n + x]) continue;
          final p = [
            at(x, y - 1),
            at(x + 1, y - 1),
            at(x + 1, y),
            at(x + 1, y + 1),
            at(x, y + 1),
            at(x - 1, y + 1),
            at(x - 1, y),
            at(x - 1, y - 1),
          ];
          final b = p.where((v) => v).length;
          if (b < 2 || b > 6) continue;
          var a = 0;
          for (var i = 0; i < 8; i++) {
            if (!p[i] && p[(i + 1) % 8]) a++;
          }
          if (a != 1) continue;
          if (pass == 0) {
            if (p[0] && p[2] && p[4]) continue;
            if (p[2] && p[4] && p[6]) continue;
          } else {
            if (p[0] && p[2] && p[6]) continue;
            if (p[0] && p[4] && p[6]) continue;
          }
          remove.add(y * n + x);
        }
      }
      for (final i in remove) {
        g[i] = false;
      }
      if (remove.isNotEmpty) changed = true;
    }
  }
}

/// A piece of centre line between two nodes (ends or forks).
class _Edge {
  _Edge(this.a, this.b, this.points);
  final int a;
  final int b;
  final List<_P> points; // from node a to node b, nodes included
  bool used = false;
  bool removed = false;
}

class _Graph {
  _Graph(this.nodePoints, this.edges, this.size);

  final int size;

  /// Every node's cells; a fork can be a small cluster of cells.
  final List<List<_P>> nodePoints;
  final List<_Edge> edges;

  static const _dirs = [
    (0, -1),
    (1, -1),
    (1, 0),
    (1, 1),
    (0, 1),
    (-1, 1),
    (-1, 0),
    (-1, -1),
  ];

  factory _Graph.fromSkeleton(List<bool> g, int n) {
    bool at(int x, int y) => x >= 0 && y >= 0 && x < n && y < n && g[y * n + x];
    List<_P> neighbours(_P p) => [
      for (final d in _dirs)
        if (at(p.x + d.$1, p.y + d.$2)) _P(p.x + d.$1, p.y + d.$2),
    ];

    final cells = <_P>[
      for (var y = 0; y < n; y++)
        for (var x = 0; x < n; x++)
          if (g[y * n + x]) _P(x, y),
    ];
    final degree = {for (final c in cells) c: neighbours(c).length};

    // Nodes: ends (one neighbour) and forks (three or more), with
    // touching fork cells merged into one node.
    final nodeOf = <_P, int>{};
    final nodePoints = <List<_P>>[];
    for (final c in cells) {
      final d = degree[c]!;
      if ((d == 1 || d >= 3 || d == 0) && !nodeOf.containsKey(c)) {
        final id = nodePoints.length;
        final group = <_P>[c];
        nodeOf[c] = id;
        if (d >= 3) {
          for (var i = 0; i < group.length; i++) {
            for (final m in neighbours(group[i])) {
              if (degree[m]! >= 3 && !nodeOf.containsKey(m)) {
                nodeOf[m] = id;
                group.add(m);
              }
            }
          }
        }
        nodePoints.add(group);
      }
    }

    final edges = <_Edge>[];
    final seen = <_P>{};

    // Walk out of every node along each neighbour that isn't the node.
    for (var id = 0; id < nodePoints.length; id++) {
      for (final start in nodePoints[id]) {
        for (final next in neighbours(start)) {
          if (nodeOf[next] == id) continue;
          if (seen.contains(next) && !nodeOf.containsKey(next)) continue;
          final path = <_P>[start, next];
          var prev = start;
          var cur = next;
          while (!nodeOf.containsKey(cur)) {
            seen.add(cur);
            final options = neighbours(cur)
                .where((m) => m != prev && !path.contains(m))
                .toList();
            if (options.isEmpty) break;
            // Prefer a node next door, then a straight step.
            options.sort((p, q) {
              final pn = nodeOf.containsKey(p) ? 0 : 1;
              final qn = nodeOf.containsKey(q) ? 0 : 1;
              if (pn != qn) return pn - qn;
              final pd = (p.x - cur.x).abs() + (p.y - cur.y).abs();
              final qd = (q.x - cur.x).abs() + (q.y - cur.y).abs();
              return pd - qd;
            });
            prev = cur;
            cur = options.first;
            path.add(cur);
          }
          final end = nodeOf[cur];
          if (end == null) continue;
          if (end == id && path.length < 4) continue;
          // Each edge is found from both ends: keep one.
          final dup = edges.any(
            (e) =>
                ((e.a == id && e.b == end) || (e.a == end && e.b == id)) &&
                e.points.length == path.length &&
                (e.points[1] == path[path.length - 2] ||
                    e.points[1] == path[1]),
          );
          if (!dup) edges.add(_Edge(id, end, path));
        }
      }
    }

    // Closed loops with no node at all.
    for (final c in cells) {
      if (seen.contains(c) || nodeOf.containsKey(c)) continue;
      final loop = <_P>[c];
      seen.add(c);
      var prev = c;
      var cur = c;
      while (true) {
        final options = neighbours(cur)
            .where((m) => m != prev && !seen.contains(m))
            .toList();
        if (options.isEmpty) break;
        prev = cur;
        cur = options.first;
        seen.add(cur);
        loop.add(cur);
      }
      if (loop.length < 6) continue;
      // Start at the leftmost cell, as a node on itself.
      var li = 0;
      for (var i = 1; i < loop.length; i++) {
        final p = loop[i];
        final q = loop[li];
        if (p.x < q.x || (p.x == q.x && p.y < q.y)) li = i;
      }
      final ordered = [...loop.sublist(li), ...loop.sublist(0, li)];
      ordered.add(ordered.first);
      final id = nodePoints.length;
      nodePoints.add([ordered.first]);
      edges.add(_Edge(id, id, ordered));
    }

    return _Graph(nodePoints, edges, n);
  }

  List<_Edge> _live(int node) => [
    for (final e in edges)
      if (!e.removed && (e.a == node || e.b == node)) e,
  ];

  /// Removes short dead-end twigs that thinning leaves at corners.
  void pruneSpurs(int minLength) {
    var changed = true;
    while (changed) {
      changed = false;
      for (final e in edges) {
        if (e.removed || e.a == e.b) continue;
        final aEnd = _live(e.a).length == 1;
        final bEnd = _live(e.b).length == 1;
        if ((aEnd ^ bEnd) && e.points.length < minLength) {
          e.removed = true;
          changed = true;
        }
      }
    }
  }

  _P _centre(int node) {
    final ps = nodePoints[node];
    return ps.reduce((p, q) => p.x < q.x || (p.x == q.x && p.y < q.y) ? p : q);
  }

  static double _angle(_P from, _P to) =>
      math.atan2((to.y - from.y).toDouble(), (to.x - from.x).toDouble());

  /// The direction an edge leaves [node], over its first few cells.
  double _leaving(_Edge e, int node) {
    final pts = e.a == node ? e.points : e.points.reversed.toList();
    final k = math.min(5, pts.length - 1);
    return _angle(pts.first, pts[k]);
  }

  /// The direction a stroke arrives with, over its last few cells.
  static double _arriving(List<_P> stroke) {
    final k = math.min(5, stroke.length - 1);
    return _angle(stroke[stroke.length - 1 - k], stroke.last);
  }

  int? _startNode(List<_Edge> open) {
    _Edge? edge;
    var index = 0;
    _P? left;
    for (final e in open) {
      for (var i = 0; i < e.points.length; i++) {
        final p = e.points[i];
        if (left == null || p.x < left.x || (p.x == left.x && p.y < left.y)) {
          left = p;
          edge = e;
          index = i;
        }
      }
    }
    if (left == null || edge == null) return null;

    // A free end, or a fork, within reach of the leftmost point.
    final reach = math.max(4, (size * 0.12).round());
    int? best;
    var bestScore = 1 << 30;
    for (final e in open) {
      for (final node in [e.a, e.b]) {
        final unused = _live(node).where((x) => !x.used).length;
        final c = _centre(node);
        final dx = c.x - left.x;
        if (dx > reach) continue;
        final score = dx * 4 + (c.y - left.y).abs() + (unused == 1 ? 0 : reach);
        if (score < bestScore) {
          bestScore = score;
          best = node;
        }
      }
    }
    if (best != null) return best;

    // Cut the piece at the leftmost point.
    if (index == 0) return edge.a;
    if (index == edge.points.length - 1) return edge.b;
    final id = nodePoints.length;
    nodePoints.add([left]);
    edge.removed = true;
    edges
      ..add(_Edge(edge.a, id, edge.points.sublist(0, index + 1)))
      ..add(_Edge(id, edge.b, edge.points.sublist(index)));
    return id;
  }

  List<List<_P>> strokes() {
    final result = <List<_P>>[];
    while (true) {
      final open = [
        for (final e in edges)
          if (!e.removed && !e.used) e,
      ];
      if (open.isEmpty) break;

      // Begin near the letter's leftmost point, the way Tamil letters are
      // usually started: at a free end if one is close to it, otherwise
      // at the leftmost point itself, cutting its piece in two there.
      final start = _startNode(open);
      if (start == null) break;

      final stroke = <_P>[];
      var node = start;
      while (true) {
        final choices = _live(node).where((e) => !e.used).toList();
        if (choices.isEmpty) break;
        _Edge next;
        if (stroke.isEmpty) {
          // First piece: a loop goes up from its leftmost point; otherwise
          // take the piece that heads most to the right.
          next = choices.reduce((p, q) {
            final pa = math.cos(_leaving(p, node));
            final qa = math.cos(_leaving(q, node));
            return pa >= qa ? p : q;
          });
        } else {
          final heading = _arriving(stroke);
          next = choices.reduce((p, q) {
            double turn(_Edge e) {
              var d = (_leaving(e, node) - heading).abs();
              if (d > math.pi) d = 2 * math.pi - d;
              return d;
            }

            return turn(p) <= turn(q) ? p : q;
          });
          // A sharp turn back means a new stroke.
          var d = (_leaving(next, node) - heading).abs();
          if (d > math.pi) d = 2 * math.pi - d;
          if (d > math.pi * 0.6) break;
        }
        next.used = true;
        var pts = next.a == node ? next.points : next.points.reversed.toList();
        if (next.a == next.b) {
          // A loop: go up first from the start.
          final k = math.min(5, pts.length - 1);
          if (pts[k].y > pts.first.y) pts = pts.reversed.toList();
        }
        stroke.addAll(stroke.isEmpty ? pts : pts.skip(1));
        node = next.a == node ? next.b : next.a;
      }
      if (stroke.isNotEmpty) result.add(stroke);
    }
    return result;
  }
}

/// Evens out the stair steps of a pixel path.
List<({double x, double y})> _smooth(List<_P> pts) {
  const r = 2;
  return [
    for (var i = 0; i < pts.length; i++)
      () {
        if (i == 0 || i == pts.length - 1) {
          return (x: pts[i].x.toDouble(), y: pts[i].y.toDouble());
        }
        var sx = 0.0, sy = 0.0, c = 0;
        for (
          var j = math.max(0, i - r);
          j <= math.min(pts.length - 1, i + r);
          j++
        ) {
          sx += pts[j].x;
          sy += pts[j].y;
          c++;
        }
        return (x: sx / c, y: sy / c);
      }(),
  ];
}
