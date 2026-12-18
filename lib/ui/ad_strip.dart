import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../services/ads.dart';

/// The one banner a menu screen may show, at its bottom. Empty when ads are
/// off.
class AdStrip extends StatelessWidget {
  const AdStrip({super.key, required this.place});

  final AdPlace place;

  @override
  Widget build(BuildContext context) =>
      AppScope.read(context).ads.banner(place) ?? const SizedBox.shrink();
}
