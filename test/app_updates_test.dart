import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poonthottam/logic/update_policy.dart';
import 'package:poonthottam/main.dart';
import 'package:poonthottam/services/app_updates.dart';
import 'package:poonthottam/services/progress_store.dart';
import 'package:poonthottam/ui/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'helpers.dart';

/// Google Play as the test says: what a check finds and how each step ends.
class FakePlay implements PlayUpdates {
  FakePlay({
    this.facts = UpdateFacts.none,
    this.offline = false,
    this.requireOutcome = UpdateOutcome.declined,
  });

  UpdateFacts facts;
  bool offline;
  UpdateOutcome requireOutcome;
  int checks = 0;
  int requires = 0;
  int offers = 0;
  int installs = 0;
  final StreamController<void> done = StreamController<void>.broadcast();

  @override
  Future<UpdateFacts> check() async {
    checks++;
    if (offline) {
      throw PlatformException(code: 'TASK_FAILURE', message: 'Install Error');
    }
    return facts;
  }

  @override
  Future<UpdateOutcome> require() async {
    requires++;
    return requireOutcome;
  }

  @override
  Future<UpdateOutcome> offer() async {
    offers++;
    return UpdateOutcome.done;
  }

  @override
  Future<void> install() async => installs++;

  @override
  Stream<void> get downloaded => done.stream;
}

const UpdateFacts fresh = UpdateFacts(
  available: true,
  immediateAllowed: true,
  flexibleAllowed: true,
  stalenessDays: 0,
);

const UpdateFacts old = UpdateFacts(
  available: true,
  immediateAllowed: true,
  flexibleAllowed: true,
  stalenessDays: forceAfterDays,
);

void main() {
  group('planUpdate', () {
    test('nothing to do when there is no update or Play is unreachable', () {
      expect(planUpdate(UpdateFacts.none), UpdatePlan.none);
    });

    test('a new update is offered, not required', () {
      expect(planUpdate(fresh), UpdatePlan.offer);
      expect(
        planUpdate(
          const UpdateFacts(
            available: true,
            flexibleAllowed: true,
            immediateAllowed: true,
            stalenessDays: forceAfterDays - 1,
          ),
        ),
        UpdatePlan.offer,
      );
    });

    test('an update is required once it is a few days old', () {
      expect(planUpdate(old), UpdatePlan.require);
    });

    test('priority 4 or 5 from the Play Developer API is required at once', () {
      for (final p in [4, 5]) {
        expect(
          planUpdate(
            UpdateFacts(
              available: true,
              immediateAllowed: true,
              flexibleAllowed: true,
              priority: p,
              stalenessDays: 0,
            ),
          ),
          UpdatePlan.require,
        );
      }
      expect(
        planUpdate(
          const UpdateFacts(
            available: true,
            immediateAllowed: true,
            flexibleAllowed: true,
            priority: 3,
            stalenessDays: 0,
          ),
        ),
        UpdatePlan.offer,
      );
    });

    test('a required update Play will only offer is still offered', () {
      expect(
        planUpdate(
          const UpdateFacts(
            available: true,
            flexibleAllowed: true,
            stalenessDays: 10,
          ),
        ),
        UpdatePlan.offer,
      );
    });

    test('a downloaded update is installed', () {
      expect(
        planUpdate(const UpdateFacts(inProgress: true, downloaded: true)),
        UpdatePlan.install,
      );
    });

    test('an interrupted required update is resumed; an offered download '
        'is left to finish', () {
      expect(
        planUpdate(
          const UpdateFacts(
            inProgress: true,
            downloading: true,
            immediateAllowed: true,
            stalenessDays: 5,
          ),
        ),
        UpdatePlan.require,
      );
      expect(
        planUpdate(
          const UpdateFacts(
            inProgress: true,
            downloading: true,
            immediateAllowed: true,
            stalenessDays: 0,
          ),
        ),
        UpdatePlan.none,
      );
    });
  });

  group('UpdateKeeper', () {
    late DateTime clock;
    DateTime now() => clock;
    setUp(() => clock = DateTime(2026, 12, 21, 9));

    test('offline or not from Play: no update screen and no prompt', () async {
      final play = FakePlay(facts: old, offline: true);
      final k = UpdateKeeper(play, now: now);
      await k.check();
      expect(play.checks, 1);
      expect(play.requires + play.offers, 0);
      expect(k.mustUpdate, isFalse);
      expect(k.busy, isFalse);
    });

    test('a check that never answers lets the app go on', () async {
      final play = _HangingPlay();
      final k = UpdateKeeper(
        play,
        now: now,
        checkTimeout: const Duration(milliseconds: 10),
      );
      await k.check();
      expect(k.mustUpdate, isFalse);
    });

    test(
      'a required update turned down keeps asking, until it is done',
      () async {
        final play = FakePlay(facts: old);
        final k = UpdateKeeper(play, now: now);
        await k.check();
        expect(play.requires, 1);
        expect(k.mustUpdate, isTrue);

        play.requireOutcome = UpdateOutcome.done;
        await k.check();
        expect(play.requires, 2);
        expect(k.mustUpdate, isFalse);
      },
    );

    test(
      'a required update that fails, or goes offline, lets the child play',
      () async {
        final play = FakePlay(facts: old);
        final k = UpdateKeeper(play, now: now);
        await k.check();
        expect(k.mustUpdate, isTrue);

        play.offline = true;
        await k.check();
        expect(k.mustUpdate, isFalse);

        play
          ..offline = false
          ..requireOutcome = UpdateOutcome.failed;
        await k.check();
        expect(k.mustUpdate, isFalse);
      },
    );

    test('a new update is offered at most once a day', () async {
      final play = FakePlay(facts: fresh);
      final k = UpdateKeeper(play, now: now);
      await k.check();
      await k.check();
      expect(play.offers, 1);
      expect(k.mustUpdate, isFalse);

      clock = clock.add(UpdateKeeper.offerEvery);
      await k.check();
      expect(play.offers, 2);
    });

    test('the last offer is remembered across app starts', () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final store = ProgressStore(SharedPreferencesAsync());
      final play = FakePlay(facts: fresh);
      TestWidgetsFlutterBinding.ensureInitialized();

      final first = UpdateKeeper(play, store: store, now: now);
      await first.start();
      expect(play.offers, 1);
      first.dispose();

      clock = clock.add(const Duration(hours: 2));
      final second = UpdateKeeper(play, store: store, now: now);
      await second.start();
      expect(play.offers, 1);
      second.dispose();
    });

    test(
      'a finished download installs when the app goes to the background',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final play = FakePlay();
        final k = UpdateKeeper(play, now: now);
        await k.start();
        play.done.add(null);
        await Future<void>.delayed(Duration.zero);
        expect(play.installs, 0);
        k.didChangeAppLifecycleState(AppLifecycleState.paused);
        await Future<void>.delayed(Duration.zero);
        expect(play.installs, 1);
        k.dispose();
      },
    );

    test(
      'coming back to the app checks again, but not every few seconds',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        final play = FakePlay();
        final k = UpdateKeeper(play, now: now);
        await k.start();
        expect(play.checks, 1);
        k.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await Future<void>.delayed(Duration.zero);
        expect(play.checks, 1);
        clock = clock.add(UpdateKeeper.recheckEvery);
        k.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await Future<void>.delayed(Duration.zero);
        expect(play.checks, 2);
        k.dispose();
      },
    );
  });

  group('the app', () {
    testWidgets('opens as usual when Play cannot be asked (offline)', (
      t,
    ) async {
      phoneSize(t);
      final play = FakePlay(facts: old, offline: true);
      final k = UpdateKeeper(play);
      await t.pumpWidget(PoonthottamApp(state: makeState(), updates: k));
      await k.check();
      await t.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byKey(const Key('update-needed')), findsNothing);
    });

    testWidgets('asks a grown-up to update after a required update is '
        'turned down, and goes back to the app once it updates', (t) async {
      phoneSize(t);
      final play = FakePlay(facts: old);
      final k = UpdateKeeper(play);
      await t.pumpWidget(PoonthottamApp(state: makeState(), updates: k));
      await t.runAsync(k.check);
      await t.pump();
      expect(find.byKey(const Key('update-needed')), findsOneWidget);
      expect(find.text('புதிய பதிப்பு தயார்!'), findsOneWidget);

      play.requireOutcome = UpdateOutcome.done;
      await t.tap(find.byKey(const Key('update-now')));
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pump();
      expect(play.requires, 2);
      expect(find.byKey(const Key('update-needed')), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}

class _HangingPlay extends NoPlayUpdates {
  @override
  Future<UpdateFacts> check() => Completer<UpdateFacts>().future;
}
