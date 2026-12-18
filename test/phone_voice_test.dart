import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/logic/parent_gate.dart';
import 'package:poonthottam/logic/progress.dart';
import 'package:poonthottam/services/speech.dart';
import 'package:poonthottam/services/tamil_voice.dart';
import 'package:poonthottam/ui/grownups_screen.dart';

import 'helpers.dart';

Map<String, String> voice(
  String name,
  String locale, {
  String network = '0',
  String features = '',
  String quality = 'normal',
}) => {
  'name': name,
  'locale': locale,
  'network_required': network,
  'features': features,
  'quality': quality,
  'latency': 'normal',
};

void main() {
  group('pickOfflineTamilVoice', () {
    test('skips a Tamil voice that needs the internet', () {
      final v = pickOfflineTamilVoice([
        voice('ta-in-x-tag-network', 'ta-IN', network: '1'),
        voice('ta-in-x-tag-local', 'ta-IN'),
      ]);
      expect(v?.name, 'ta-in-x-tag-local');
    });

    test('skips a Tamil voice that is listed but not downloaded', () {
      final v = pickOfflineTamilVoice([
        voice(
          'ta-in-x-tad-local',
          'ta-IN',
          features: 'networkTimeoutMs\tnotInstalled\tnetworkRetriesCount',
        ),
      ]);
      expect(v, isNull);
    });

    test('a voice named -network counts as online when no flag is given', () {
      expect(
        pickOfflineTamilVoice([
          {'name': 'ta-in-x-tag-network', 'locale': 'ta-IN'},
        ]),
        isNull,
      );
    });

    test('no Tamil voice, an empty list or no list gives none', () {
      expect(
        pickOfflineTamilVoice([
          voice('en-us-x-sfg-local', 'en-US'),
          voice('hi-in-x-hia-local', 'hi-IN'),
          voice('te-in-x-tem-local', 'te-IN'),
        ]),
        isNull,
      );
      expect(pickOfflineTamilVoice([]), isNull);
      expect(pickOfflineTamilVoice(null), isNull);
    });

    test('ignores broken entries', () {
      final v = pickOfflineTamilVoice([
        null,
        'ta-IN',
        {'name': '', 'locale': 'ta-IN'},
        {'name': 'x'},
        voice('ta-in-x-tag-local', 'ta-IN'),
      ]);
      expect(v?.name, 'ta-in-x-tag-local');
    });

    test('India first, then the better quality voice', () {
      final v = pickOfflineTamilVoice([
        voice('ta-lk-local', 'ta-LK', quality: 'very high'),
        voice('ta-in-low', 'ta-IN', quality: 'low'),
        voice('ta-in-high', 'ta_IN', quality: 'high'),
      ]);
      expect(v?.name, 'ta-in-high');
      final lk = pickOfflineTamilVoice([
        voice('ta-lk-local', 'ta-LK'),
        voice('tamil', 'ta'),
      ]);
      expect(lk, isNotNull);
      expect(lk!.isTamil, isTrue);
    });
  });

  group('voiceOrder', () {
    test(
      'phone first, clip as backup, when the phone has an offline voice',
      () {
        expect(
          voiceOrder(
            preferPhone: true,
            phoneOffline: true,
            phoneCanSpeak: true,
            hasClip: true,
          ),
          [VoiceSource.phone, VoiceSource.clip],
        );
      },
    );

    test('clip first on a phone with no offline Tamil voice', () {
      expect(
        voiceOrder(
          preferPhone: true,
          phoneOffline: false,
          phoneCanSpeak: true,
          hasClip: true,
        ),
        [VoiceSource.clip, VoiceSource.phone],
      );
      expect(
        voiceOrder(
          preferPhone: true,
          phoneOffline: false,
          phoneCanSpeak: false,
          hasClip: true,
        ),
        [VoiceSource.clip],
      );
    });

    test('a word with no clip uses the phone voice', () {
      expect(
        voiceOrder(
          preferPhone: false,
          phoneOffline: true,
          phoneCanSpeak: true,
          hasClip: false,
        ),
        [VoiceSource.phone],
      );
      expect(
        voiceOrder(
          preferPhone: true,
          phoneOffline: false,
          phoneCanSpeak: false,
          hasClip: false,
        ),
        isEmpty,
      );
    });

    test("the grown-up's choice of the app voice puts clips first", () {
      expect(
        voiceOrder(
          preferPhone: false,
          phoneOffline: true,
          phoneCanSpeak: true,
          hasClip: true,
        ),
        [VoiceSource.clip, VoiceSource.phone],
      );
    });
  });

  group('findTamilVoice', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('flutter_tts');
    late List<MethodCall> calls;

    void fakeEngine({
      required bool available,
      Object? voices,
      int setVoiceResult = 1,
    }) {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'isLanguageAvailable' => available,
              'getVoices' => voices,
              'setVoice' => setVoiceResult,
              'setLanguage' => available ? 1 : 0,
              _ => 1,
            };
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
    }

    test('chooses the offline Tamil voice on the phone', () async {
      fakeEngine(
        available: true,
        voices: [
          voice('ta-in-x-tag-network', 'ta-IN', network: '1'),
          voice('ta-in-x-tag-local', 'ta-IN'),
        ],
      );
      final found = await findTamilVoice(FlutterTts());
      expect(found.offline?.name, 'ta-in-x-tag-local');
      expect(found.canSpeak, isTrue);
      final set = calls.firstWhere((c) => c.method == 'setVoice');
      expect(set.arguments, {'name': 'ta-in-x-tag-local', 'locale': 'ta-IN'});
      expect(calls.any((c) => c.method == 'setLanguage'), isFalse);
    });

    test('an online-only Tamil voice is only a backup', () async {
      fakeEngine(
        available: true,
        voices: [voice('ta-in-x-tag-network', 'ta-IN', network: '1')],
      );
      final found = await findTamilVoice(FlutterTts());
      expect(found.offline, isNull);
      expect(found.canSpeak, isTrue);
      expect(calls.any((c) => c.method == 'setLanguage'), isTrue);
    });

    test('no Tamil on the phone', () async {
      fakeEngine(available: false, voices: [voice('en', 'en-US')]);
      final found = await findTamilVoice(FlutterTts());
      expect(found.offline, isNull);
      expect(found.canSpeak, isFalse);
    });

    test('a voice the engine will not switch to is not used first', () async {
      fakeEngine(
        available: false,
        voices: [voice('ta-in-x-tag-local', 'ta-IN')],
        setVoiceResult: 0,
      );
      final found = await findTamilVoice(FlutterTts());
      expect(found.offline, isNull);
      expect(found.canSpeak, isFalse);
    });

    test('an engine that lists no voices', () async {
      fakeEngine(available: true, voices: null);
      final found = await findTamilVoice(FlutterTts());
      expect(found.offline, isNull);
      expect(found.canSpeak, isTrue);
    });
  });

  test('the app-voice choice is remembered', () {
    expect(Settings().appVoice, isFalse);
    expect(Settings.fromJson(null).appVoice, isFalse);
    expect(Settings.fromJson({'sound': true}).appVoice, isFalse);
    final s = Settings(appVoice: true);
    expect(Settings.fromJson(s.toJson()).appVoice, isTrue);
  });

  test('the app tells the speaker which voice to prefer', () {
    final speaker = RecordingSpeaker();
    final state = makeState(speaker: speaker);
    expect(speaker.preferPhoneVoice, isTrue);
    state.updateSettings((s) => s.appVoice = true);
    expect(speaker.preferPhoneVoice, isFalse);
  });

  Future<void> openGrownUps(
    WidgetTester tester,
    RecordingSpeaker speaker,
  ) async {
    phoneSize(tester);
    final state = makeState(speaker: speaker);
    final gate = ParentGate(rng: Random(1));
    await tester.pumpWidget(wrap(state, GrownUpsScreen(gate: gate)));
    await tester.enterText(
      find.byKey(const Key('gate-answer')),
      '${gate.a * gate.b}',
    );
    await tester.tap(find.byKey(const Key('gate-open')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('setting-phone-voice')),
      300,
    );
  }

  testWidgets(
    'grown-ups can switch between the phone voice and the app voice',
    (tester) async {
      final speaker = RecordingSpeaker(
        phone: const TtsVoice(name: 'ta-in-x-tag-local', locale: 'ta-IN'),
      );
      await openGrownUps(tester, speaker);
      expect(speaker.voiceChecks, 1);
      final tile = find.byKey(const Key('setting-phone-voice'));
      expect(tester.widget<SwitchListTile>(tile).value, isTrue);
      expect(speaker.usingPhoneVoice, isTrue);

      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: tile, matching: find.byType(Switch)),
      );
      await tester.pump();
      expect(tester.widget<SwitchListTile>(tile).value, isFalse);
      expect(speaker.preferPhoneVoice, isFalse);
      expect(speaker.usingPhoneVoice, isFalse);
      expect(find.textContaining("Off: the app's own voice"), findsOneWidget);
    },
  );

  testWidgets('a phone with no Tamil voice uses the app voice', (tester) async {
    final speaker = RecordingSpeaker();
    await openGrownUps(tester, speaker);
    final tile = tester.widget<SwitchListTile>(
      find.byKey(const Key('setting-phone-voice')),
    );
    expect(tile.value, isFalse);
    expect(tile.onChanged, isNull);
    expect(
      find.textContaining('no Tamil voice that works offline'),
      findsOneWidget,
    );
    expect(speaker.usingPhoneVoice, isFalse);
  });
}
