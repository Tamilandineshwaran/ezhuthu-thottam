import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_state.dart';
import 'services/progress_store.dart';
import 'services/purchases.dart';
import 'services/speech.dart';
import 'ui/home_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = ProgressStore(SharedPreferencesAsync());
  final progress = await store.load();
  final speaker = DeviceSpeaker();
  await speaker.init();
  final purchases = PlayPurchases(store);
  // Prices and subscription status load in the background; the cached
  // unlock is enough to start offline.
  purchases.init();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(
    EzhuthuThottamApp(
      state: AppState(
        progress: progress,
        speaker: speaker,
        entitlement: purchases,
        store: store,
      ),
    ),
  );
}

class EzhuthuThottamApp extends StatelessWidget {
  const EzhuthuThottamApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: MaterialApp(
        title: 'Ezhuthu Thottam',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const HomeScreen(),
      ),
    );
  }
}
