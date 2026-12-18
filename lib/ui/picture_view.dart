import 'package:material_ui/material_ui.dart';

import '../data/word_photos.dart';
import 'theme.dart';

/// The emoji without variation selectors.
String pictureKey(String emoji) => emoji.replaceAll('\uFE0F', '');

/// The bundled photo for the Tamil [word], or null when there is none.
String? photoAsset(String word) {
  final p = wordPhotos[word];
  return p == null ? null : 'assets/photos/${p.file}.webp';
}

/// Which way a picture's animal or vehicle looks.
enum Facing { left, right, front }

/// Most emoji animals look left. These look right.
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

/// A picture word's picture: the word's real photo when the app has one, the
/// emoji otherwise. Both are in the app, so it works offline.
class PictureView extends StatelessWidget {
  const PictureView(
    this.emoji, {
    super.key,
    required this.size,
    this.word = '',
  });

  final String emoji;

  /// The Tamil word, to find its photo. Empty shows the emoji.
  final String word;

  /// Width and height of the square the picture fills.
  final double size;

  @override
  Widget build(BuildContext context) {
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
    final photo = photoAsset(word);
    if (photo == null) return font;
    return PhotoFrame(
      size: size,
      child: Image.asset(
        photo,
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stack) => font,
      ),
    );
  }
}

/// A rounded photo with a white edge, like a printed picture card.
class PhotoFrame extends StatelessWidget {
  const PhotoFrame({super.key, required this.size, required this.child});

  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('word-photo'),
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.03),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(size * 0.16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 8,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.13),
      child: child,
    ),
  );
}
