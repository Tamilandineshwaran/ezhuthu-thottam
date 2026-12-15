import 'dart:math';

enum GateResult { open, wrong, locked }

/// A grown-up check: a multiplication question with numbers from 6 to 9,
/// typed on a number pad. Three wrong answers lock it for 30 seconds.
class ParentGate {
  ParentGate({Random? rng, DateTime Function()? now})
    : _rng = rng ?? Random(),
      _now = now ?? DateTime.now {
    newQuestion();
  }

  static const int maxTries = 3;
  static const Duration lockTime = Duration(seconds: 30);

  final Random _rng;
  final DateTime Function() _now;

  late int a;
  late int b;
  int _wrong = 0;
  DateTime? _lockedUntil;

  String get question => '$a × $b';

  void newQuestion() {
    a = 6 + _rng.nextInt(4);
    b = 6 + _rng.nextInt(4);
  }

  bool get locked {
    final until = _lockedUntil;
    if (until == null) return false;
    if (_now().isBefore(until)) return true;
    _lockedUntil = null;
    _wrong = 0;
    return false;
  }

  Duration get lockRemaining {
    final until = _lockedUntil;
    if (until == null) return Duration.zero;
    final left = until.difference(_now());
    return left.isNegative ? Duration.zero : left;
  }

  GateResult check(String input) {
    if (locked) return GateResult.locked;
    if (int.tryParse(input.trim()) == a * b) {
      _wrong = 0;
      return GateResult.open;
    }
    _wrong++;
    newQuestion();
    if (_wrong >= maxTries) {
      _lockedUntil = _now().add(lockTime);
      return GateResult.locked;
    }
    return GateResult.wrong;
  }
}
