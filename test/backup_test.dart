import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/data/letters.dart';
import 'package:poonthottam/data/pet_items.dart';
import 'package:poonthottam/logic/backup_code.dart';
import 'package:poonthottam/logic/parent_gate.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/ui/grownups_screen.dart';

import 'helpers.dart';

final _day = DateTime(2026, 12, 15);

Progress _fullGarden() {
  final p = Progress();
  for (final l in Alphabet.all) {
    p.markTraced(l, _day);
    p.letters[l.id]!
      ..quizWins = 2
      ..misses = 3
      ..lastWinRound = 7;
  }
  p
    ..playRounds = 40
    ..recordWordWin(_day)
    ..recordBonus(_day);
  p.pet.get(petItemsById['flower']!, toSpend: 100, bloomed: 50);
  return p;
}

/// A code whose checksum is right, whatever is inside.
String _code(Object? json) {
  final body = base64Url.encode(gzip.encode(utf8.encode(jsonEncode(json))));
  var h = 0x811C9DC5;
  for (final c in body.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
  }
  return 'KUTTI1-${h.toRadixString(16).padLeft(8, '0')}-$body';
}

Matcher _fails(BackupProblem problem) => throwsA(
  isA<BackupException>().having((e) => e.problem, 'problem', problem),
);

void main() {
  test('a full garden comes back whole, without the settings', () {
    final p = _fullGarden()..settings.leftHanded = true;
    final code = makeBackupCode(p);
    expect(code.length, lessThan(maxBackupLength));
    final copy = readBackupCode(code);
    expect(copy.toJson()..remove('settings'), p.toJson()..remove('settings'));
    expect(copy.settings.leftHanded, isFalse);
  });

  test('line breaks and spaces added on the way are ignored', () {
    final p = _fullGarden();
    final code = makeBackupCode(p);
    final broken = ' ${code.substring(0, 20)}\n${code.substring(20)} \n';
    expect(readBackupCode(broken).totalFlowers, p.totalFlowers);
  });

  test('damaged codes are turned away', () {
    final code = makeBackupCode(_fullGarden());
    final i = code.length ~/ 2;
    final swapped = code[i] == 'A' ? 'B' : 'A';
    for (final bad in [
      '',
      'hello',
      'KUTTI1-',
      'KUTTI1-%%%',
      code.substring(0, code.length - 12),
      code.replaceRange(i, i + 1, swapped),
      _code([1, 2]),
      _code({'v': 1}),
      'KUTTI1-${'A' * maxBackupLength}',
    ]) {
      expect(() => readBackupCode(bad), _fails(BackupProblem.damaged));
    }
  });

  test('a code from a newer app asks for an update', () {
    expect(
      () => readBackupCode(
        _code({'v': Progress.schemaVersion + 1, 'letters': <String, Object>{}}),
      ),
      _fails(BackupProblem.newerApp),
    );
  });

  testWidgets('a grown-up copies a code and restores it on another phone', (
    tester,
  ) async {
    phoneSize(tester, size: const Size(412, 4000));
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    Future<void> openArea(Progress p) async {
      final gate = ParentGate(rng: Random(1));
      await tester.pumpWidget(
        KeyedSubtree(
          key: UniqueKey(),
          child: wrap(makeState(progress: p), GrownUpsScreen(gate: gate)),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('gate-answer')),
        '${gate.a * gate.b}',
      );
      await tester.tap(find.byKey(const Key('gate-open')));
      await tester.pumpAndSettle();
    }

    Future<void> tap(String key) async {
      await tester.ensureVisible(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    Future<void> pasteCode(String code) async {
      await tap('backup-restore');
      await tester.enterText(find.byKey(const Key('backup-code')), code);
      await tap('backup-code-next');
    }

    final old = _fullGarden();
    await openArea(old);
    await tap('backup-copy');
    expect(clipboard, startsWith('KUTTI1-'));

    final fresh = Progress()..settings.leftHanded = true;
    await openArea(fresh);
    await pasteCode('nope');
    expect(find.textContaining('not complete'), findsOneWidget);
    expect(fresh.totalFlowers, 0);

    await pasteCode(clipboard!);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fresh.totalFlowers, 0, reason: 'nothing changes until confirmed');

    await pasteCode(clipboard!);
    await tap('restore-confirm');
    expect(fresh.totalFlowers, old.totalFlowers);
    expect(fresh.pet.owned, old.pet.owned);
    expect(fresh.settings.leftHanded, isTrue);
    expect(find.text('The garden is restored.'), findsOneWidget);
  });
}
