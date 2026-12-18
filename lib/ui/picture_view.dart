import 'package:material_ui/material_ui.dart';

import '../data/picture_assets.dart';
import 'theme.dart';

/// The emoji without variation selectors, the way pictures are named.
String pictureKey(String emoji) => emoji.replaceAll('\uFE0F', '');

/// The bundled 3D picture for [emoji], or null when there is none.
String? pictureAsset(String emoji) {
  final k = pictureKey(emoji);
  if (!bundledPictures.contains(k)) return null;
  final name = k.runes.map((r) => r.toRadixString(16)).join('-');
  return 'assets/pictures/$name.webp';
}

/// Which way a picture's animal or vehicle looks.
enum Facing { left, right, front }

/// Most of the bundled pictures look left. These look right.
const Set<String> _lookRight = {'🐋', '🐬', '🦕', '🦜', '🐥', '✈'};

/// These look at us (or straight up), so they move in place, not across.
const Set<String> _lookFront = {
  '🦁', '🐻', '🐸', '🐺', '🦊', '🐼', '🐶', '🐯', '🐒', '🦉', '🐧', //
  '🐾', '🦀', '🦑', '🐞', '🦂', '🕷', '🪲', '🐊', '🐍', '🪱', '🦎',
  '🚆', '🚂', '🚇', '🐙',
};

Facing pictureFacing(String emoji) {
  final k = pictureKey(emoji);
  if (_lookRight.contains(k)) return Facing.right;
  if (_lookFront.contains(k)) return Facing.front;
  return Facing.left;
}

/// A picture word's picture: the bundled 3D picture when there is one, the
/// emoji font otherwise. Both are in the app, so it works offline.
class PictureView extends StatelessWidget {
  const PictureView(this.emoji, {super.key, required this.size});

  final String emoji;

  /// Width and height of the square the picture fills.
  final double size;

  @override
  Widget build(BuildContext context) {
    final asset = pictureAsset(emoji);
    final font = SizedBox(
      width: size,
      height: size,
      child: FittedBox(
        child: Text(
          emoji,
          style: TextStyle(fontSize: size, fontFamily: fontEmoji, height: 1.1),
        ),
      ),
    );
    if (asset == null) return font;
    return Image.asset(
      asset,
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
      semanticLabel: null,
      excludeFromSemantics: true,
      errorBuilder: (context, error, stack) => font,
    );
  }
}
