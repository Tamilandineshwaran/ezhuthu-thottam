import 'dart:async';

import 'package:flutter/services.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/parent_gate.dart';
import '../services/purchases.dart';
import 'theme.dart';
import 'widgets.dart';

const String appVersion = '1.0.0';

const String privacySummary =
    'Tamil Alphabets with Kutti collects no personal information. There is no account, '
    'no ads, no analytics and no tracking. Your child\'s progress is saved only '
    'on this phone and is never sent anywhere. Subscriptions are handled by '
    'Google Play under Google\'s own privacy policy.';

/// The bundled voice is CC BY 4.0, which asks for this credit.
const String voiceCredit =
    'Voice: Tamil female voice from the Fastspeech2_HS project of the '
    'Speech Technologies Lab, IIT Madras, licensed CC BY 4.0 '
    '(creativecommons.org/licenses/by/4.0). Clips were made with it and '
    'changed in speed, pitch and loudness.';

const String privacyPolicyUrl =
    'https://claude.ai/artifact/P8Ly7g8qQmfyGzAbXxxcvj';

class GrownUpsScreen extends StatefulWidget {
  const GrownUpsScreen({super.key, this.gate});

  /// Injected in tests to fix the question.
  final ParentGate? gate;

  @override
  State<GrownUpsScreen> createState() => _GrownUpsScreenState();
}

class _GrownUpsScreenState extends State<GrownUpsScreen> {
  late final ParentGate gate = widget.gate ?? ParentGate();
  final TextEditingController answer = TextEditingController();
  bool open = false;
  String note = '';
  Timer? _tick;

  @override
  void dispose() {
    answer.dispose();
    _tick?.cancel();
    super.dispose();
  }

  void _check() {
    final result = gate.check(answer.text);
    answer.clear();
    setState(() {
      switch (result) {
        case GateResult.open:
          open = true;
        case GateResult.wrong:
          note = 'Not quite. Ask a grown-up to help.';
        case GateResult.locked:
          note = 'Please wait ${gate.lockRemaining.inSeconds} seconds.';
          _tick?.cancel();
          _tick = Timer.periodic(const Duration(seconds: 1), (t) {
            if (!mounted) return;
            setState(() {
              if (gate.locked) {
                note = 'Please wait ${gate.lockRemaining.inSeconds} seconds.';
              } else {
                note = '';
                t.cancel();
              }
            });
          });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return KidScaffold(
      title: 'For grown-ups',
      body: open ? const _GrownUpArea() : _gate(context),
    );
  }

  Widget _gate(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Panel(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Answer to continue', style: text.titleLarge),
                const SizedBox(height: 8),
                Text(
                  gate.question,
                  key: const Key('gate-question'),
                  style: text.headlineLarge,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('gate-answer'),
                  controller: answer,
                  enabled: !gate.locked,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  autocorrect: false,
                  enableSuggestions: false,
                  style: text.headlineMedium,
                  decoration: const InputDecoration(
                    labelText: 'Answer',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _check(),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('gate-open'),
                  onPressed: gate.locked ? null : _check,
                  child: const Text('Open'),
                ),
                const SizedBox(height: 8),
                Text(note, key: const Key('gate-note'), style: text.bodySmall),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GrownUpArea extends StatelessWidget {
  const _GrownUpArea();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final p = app.progress;
    final practice = p.needsPractice();
    final days = p.daysPractised(app.now);

    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: text.titleLarge),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );

    return ListView(
      key: const Key('grownup-area'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        section('Progress', [
          for (final bed in Bed.values) _BedBars(bed: bed),
          const SizedBox(height: 8),
          Text(
            'Practised on $days of the last 14 days.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 8),
          if (practice.isEmpty)
            Text('No letters need extra practice yet.', style: text.bodyMedium)
          else ...[
            Text('Letters to practise together:', style: text.bodyMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final l in practice)
                  Chip(
                    label: Text(
                      '${l.glyph}  ${l.roman}',
                      style: glyphStyle(20),
                    ),
                    backgroundColor: Palette.marigold,
                  ),
              ],
            ),
          ],
        ]),
        if (app.entitlement case final PlayPurchases store)
          section('Full garden', [_Subscription(store: store)])
        else
          section('Full garden', [
            Text(
              app.unlocked
                  ? 'Every letter is open.'
                  : 'Subscriptions are not available here.',
            ),
          ]),
        section('Settings', [
          SwitchListTile(
            key: const Key('setting-sound'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Sound'),
            value: app.settings.soundOn,
            onChanged: (v) => app.updateSettings((s) => s.soundOn = v),
          ),
          SwitchListTile(
            key: const Key('setting-slow'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Slower voice'),
            value: app.settings.slowVoice,
            onChanged: (v) => app.updateSettings((s) => s.slowVoice = v),
          ),
          SwitchListTile(
            key: const Key('setting-left'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Left-handed tracing'),
            subtitle: const Text(
              'Moves tracing buttons to the left when the phone is sideways.',
            ),
            value: app.settings.leftHanded,
            onChanged: (v) => app.updateSettings((s) => s.leftHanded = v),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('reset-progress'),
            onPressed: () => _confirmReset(context, app),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Reset progress'),
          ),
        ]),
        section('Privacy', [
          Text(privacySummary, style: text.bodyMedium),
          const SizedBox(height: 8),
          TextButton.icon(
            key: const Key('privacy-policy-link'),
            onPressed: () => launchUrl(
              Uri.parse(privacyPolicyUrl),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Read the full privacy policy'),
          ),
        ]),
        section('About', [
          Text(
            'Tamil Alphabets with Kutti (குட்டியுடன் தமிழ் எழுத்துகள்) version $appVersion',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Font: Baloo Thambi 2, SIL Open Font License 1.1.',
            style: text.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            voiceCredit,
            key: const Key('voice-credit'),
            style: text.bodySmall,
          ),
        ]),
      ],
    );
  }

  Future<void> _confirmReset(BuildContext context, AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset progress?'),
        content: const Text(
          'This empties the garden and clears every letter. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('reset-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok == true) app.resetProgress();
  }
}

class _BedBars extends StatelessWidget {
  const _BedBars({required this.bed});

  final Bed bed;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = app.progress.countsFor(bed);
    final text = Theme.of(context).textTheme;
    Widget bar(String label, int v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(width: 72, child: Text(label, style: text.bodySmall)),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: c.total == 0 ? 0 : v / c.total,
                minHeight: 12,
                color: Palette.leaf,
                backgroundColor: Palette.line,
              ),
            ),
          ),
          SizedBox(
            width: 64,
            child: Text(' $v / ${c.total}', style: text.bodySmall),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(bedLabel(bed), style: text.titleMedium),
          bar('Seen', c.seen),
          bar('Traced', c.traced),
          bar('Bloomed', c.bloomed),
        ],
      ),
    );
  }
}

class _Subscription extends StatelessWidget {
  const _Subscription({required this.store});

  final PlayPurchases store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final text = Theme.of(context).textTheme;
        final children = <Widget>[];
        if (store.unlocked) {
          children.add(
            Text('Active. Every letter is open.', style: text.bodyLarge),
          );
          children.add(const SizedBox(height: 4));
          children.add(
            Text(
              'To change or cancel, open Google Play, tap your profile, then Payments & subscriptions.',
              style: text.bodySmall,
            ),
          );
        } else {
          children.add(
            Text(
              'The free garden has 43 letters. The full garden opens all 247 letters, '
              'including every உயிர்மெய் family.',
              style: text.bodyMedium,
            ),
          );
          children.add(const SizedBox(height: 8));
          switch (store.state) {
            case StoreState.loading:
              children.add(const LinearProgressIndicator());
            case StoreState.unavailable:
              children.add(
                Text(
                  'Google Play is not reachable right now. Connect to the internet to see plans.',
                  style: text.bodySmall,
                ),
              );
            case StoreState.ready:
              if (store.products.isEmpty) {
                children.add(
                  Text('Plans are not set up yet.', style: text.bodySmall),
                );
              }
              for (final ProductDetails pd in store.products) {
                children.add(
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FilledButton(
                      key: Key('buy-${pd.id}'),
                      onPressed: store.busy ? null : () => store.buy(pd),
                      child: Text('${pd.title.split(' (').first}  ${pd.price}'),
                    ),
                  ),
                );
              }
          }
        }
        children.add(const SizedBox(height: 8));
        children.add(
          OutlinedButton(
            key: const Key('restore'),
            onPressed: store.busy ? null : store.restore,
            child: const Text('Restore purchases'),
          ),
        );
        if (store.note != null) {
          children.add(const SizedBox(height: 8));
          children.add(Text(store.note!, style: text.bodyMedium));
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      },
    );
  }
}
