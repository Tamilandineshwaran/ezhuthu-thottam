import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../data/letters.dart';
import 'learn_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class LettersScreen extends StatefulWidget {
  const LettersScreen({super.key, this.initialBed = Bed.uyir});

  final Bed initialBed;

  @override
  State<LettersScreen> createState() => _LettersScreenState();
}

class _LettersScreenState extends State<LettersScreen> {
  late Bed bed = widget.initialBed;
  int family = 0;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final letters = bed == Bed.uyirmei
        ? Alphabet.uyirmeiFamilies[family]
        : Alphabet.ofBed(bed);

    void open(Letter l) {
      if (!app.canOpen(l)) {
        showLockedSheet(context);
        return;
      }
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => LearnScreen(letter: l)));
    }

    return KidScaffold(
      title: 'எழுத்துகள்',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final b in Bed.values)
                ChoiceChip(
                  key: Key('bed-${b.name}'),
                  label: Text(bedLabel(b), style: glyphStyle(18)),
                  tooltip: bedEnglishName(b),
                  selected: bed == b,
                  showCheckmark: false,
                  selectedColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.55),
                  side: BorderSide(
                    color: bed == b ? Palette.leaf : Colors.transparent,
                    width: 3,
                  ),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  onSelected: (_) => setState(() => bed = b),
                ),
            ],
          ),
          if (bed == Bed.uyirmei) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 64,
              child: ListView.separated(
                key: const Key('family-chips'),
                scrollDirection: Axis.horizontal,
                itemCount: 18,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, c) {
                  final selected = c == family;
                  final open = app.canOpen(Alphabet.uyirmeiFamilies[c].first);
                  return Semantics(
                    button: true,
                    selected: selected,
                    label:
                        'Family ${Alphabet.mei[c].roman}${open ? '' : ', locked'}',
                    excludeSemantics: true,
                    child: Material(
                      color: selected ? Palette.ink : Palette.panel,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        key: Key('family-$c'),
                        customBorder: const StadiumBorder(),
                        onTap: () => setState(() => family = c),
                        child: Container(
                          width: 64,
                          alignment: Alignment.center,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                consonantBases[c],
                                style: glyphStyle(
                                  26,
                                  color: selected
                                      ? Palette.marigold
                                      : Palette.ink,
                                ),
                              ),
                              if (!open)
                                Icon(
                                  Icons.lock_rounded,
                                  size: 14,
                                  color: selected
                                      ? Palette.marigold
                                      : Palette.soft,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            _FamilyPattern(family: family),
          ],
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 110,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: letters.length,
            itemBuilder: (context, i) {
              final l = letters[i];
              return LetterTile(
                key: Key('tile-${l.id}'),
                letter: l,
                stage: app.progress.stageOf(l),
                locked: !app.canOpen(l),
                onTap: () => open(l),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Shows "க் + அ = க" so children see how a vowel joins a consonant.
class _FamilyPattern extends StatelessWidget {
  const _FamilyPattern({required this.family});

  final int family;

  @override
  Widget build(BuildContext context) {
    final style = glyphStyle(34);
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: FittedBox(
        child: Text(
          '${Alphabet.meiOf(family).glyph}  +  ${Alphabet.uyir.first.glyph}  =  '
          '${Alphabet.uyirmeiFamilies[family].first.glyph}',
          style: style,
        ),
      ),
    );
  }
}
