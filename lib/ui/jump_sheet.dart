import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/letters.dart';
import 'theme.dart';
import 'widgets.dart';

/// Lets the child (or a grown-up) jump straight to any letter: pick vowels,
/// consonants, aytham or one consonant family, then the letter.
/// Returns the chosen letter, or null if the sheet was closed.
Future<Letter?> showJumpSheet(BuildContext context, Letter current) {
  return showModalBottomSheet<Letter>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette.panel,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.85,
      child: _JumpSheet(current: current),
    ),
  );
}

/// A place a child can jump to: one bed, or one family of combined letters.
class _Place {
  const _Place(this.bed, [this.family = 0]);

  final Bed bed;
  final int family;

  List<Letter> get letters => bed == Bed.uyirmei
      ? Alphabet.uyirmeiFamilies[family]
      : Alphabet.ofBed(bed);

  @override
  bool operator ==(Object other) =>
      other is _Place && other.bed == bed && other.family == family;

  @override
  int get hashCode => Object.hash(bed, family);
}

class _JumpSheet extends StatefulWidget {
  const _JumpSheet({required this.current});

  final Letter current;

  @override
  State<_JumpSheet> createState() => _JumpSheetState();
}

class _JumpSheetState extends State<_JumpSheet> {
  late _Place place = _Place(
    widget.current.bed,
    widget.current.bed == Bed.uyirmei ? widget.current.family : 0,
  );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final text = Theme.of(context).textTheme;

    Widget chip(_Place p, String label, {Key? key, bool locked = false}) {
      final selected = p == place;
      return ChoiceChip(
        key: key,
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: glyphStyle(
                20,
                color: selected ? Palette.marigold : Palette.ink,
              ),
            ),
            if (locked)
              Icon(
                Icons.lock_rounded,
                size: 14,
                color: selected ? Palette.marigold : Palette.soft,
              ),
          ],
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: Palette.ink,
        backgroundColor: Palette.marigold,
        side: const BorderSide(color: Palette.ink, width: 3),
        shape: const StadiumBorder(),
        onSelected: (_) => setState(() => place = p),
      );
    }

    final letters = place.letters;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Go to a letter', style: text.titleLarge)),
                IconButton(
                  key: const Key('jump-close'),
                  tooltip: 'Close',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in [Bed.uyir, Bed.mei, Bed.aytham])
                  chip(_Place(b), bedLabel(b), key: Key('jump-bed-${b.name}')),
              ],
            ),
            const SizedBox(height: 8),
            Text(bedLabel(Bed.uyirmei), style: text.titleMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var c = 0; c < consonantBases.length; c++)
                  chip(
                    _Place(Bed.uyirmei, c),
                    consonantBases[c],
                    key: Key('jump-family-$c'),
                    locked: !app.canOpen(Alphabet.uyirmeiFamilies[c].first),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.builder(
                key: const Key('jump-grid'),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 96,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: letters.length,
                itemBuilder: (context, i) {
                  final l = letters[i];
                  final locked = !app.canOpen(l);
                  return LetterTile(
                    key: Key('jump-${l.id}'),
                    letter: l,
                    stage: app.progress.stageOf(l),
                    locked: locked,
                    onTap: () {
                      if (locked) {
                        showLockedSheet(context);
                      } else {
                        Navigator.of(context).pop(l);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
