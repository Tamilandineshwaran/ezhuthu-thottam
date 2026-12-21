import 'package:material_ui/material_ui.dart';

import '../services/app_updates.dart';
import 'pet_screen.dart';
import 'theme.dart';

/// Shows the app, or, when a required update was turned down, a page that
/// asks a grown-up to update. The app stays underneath so nothing is lost.
class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key, required this.keeper, required this.child});

  final UpdateKeeper keeper;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: keeper,
    builder: (context, _) => Stack(
      children: [
        child,
        if (keeper.mustUpdate)
          Positioned.fill(child: UpdateNeededPage(keeper: keeper)),
      ],
    ),
  );
}

class UpdateNeededPage extends StatelessWidget {
  const UpdateNeededPage({super.key, required this.keeper});

  final UpdateKeeper keeper;

  @override
  Widget build(BuildContext context) => Material(
    key: const Key('update-needed'),
    color: Palette.panel,
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 170,
                child: CustomPaint(
                  painter: KuttiPainter(
                    idle: 0,
                    act: 0,
                    mood: KuttiMood.happy,
                    asleep: false,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'புதிய பதிப்பு தயார்!',
                textAlign: TextAlign.center,
                style: glyphStyle(30, color: Palette.leafDark),
              ),
              const SizedBox(height: 10),
              const Text(
                'A new version of the app is ready. Ask a grown-up to '
                'update it to keep playing.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: fontLatin,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Palette.soft,
                ),
              ),
              const SizedBox(height: 24),
              ListenableBuilder(
                listenable: keeper,
                builder: (context, _) => keeper.busy
                    ? const SizedBox.square(
                        dimension: 56,
                        child: CircularProgressIndicator(),
                      )
                    : FilledButton.icon(
                        key: const Key('update-now'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Palette.leaf,
                          minimumSize: const Size(220, 64),
                          textStyle: const TextStyle(
                            fontFamily: fontLatin,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        onPressed: keeper.check,
                        icon: const Icon(Icons.system_update_rounded),
                        label: const Text('Update'),
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
