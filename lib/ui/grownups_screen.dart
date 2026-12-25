import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../data/letters.dart';
import '../logic/backup_code.dart';
import '../logic/parent_gate.dart';
import '../logic/progress.dart';
import '../services/ad_free.dart';
import 'theme.dart';
import 'widgets.dart';

const String appVersion = '1.0.0';

const String privacySummary =
    'Tamil Alphabets with Kutti has no account, no sign-in, no analytics and no '
    'tracking. Your child\'s progress is saved on this phone, and in your own '
    'Google backup if the phone has that on. The app is free '
    'and shows family-safe ads from Google AdMob. Every ad request is marked as '
    'coming from a child, so ads are never personalised, and the app does not use '
    'the phone\'s advertising ID. The one-time purchase to remove ads is handled '
    'by Google Play; the app never sees payment details.';

/// Explains the ads to the grown-up.
const String adsSummary =
    'The app is free, and every letter is open. It is paid for by one small ad '
    'at the bottom of the home, games and garden screens. Ads never show while '
    'your child learns, traces or plays a game, and never when the app opens. '
    'In Kutti\'s corner your child can also choose to watch a short video ad '
    'for a bonus flower, up to 3 a day, after a second screen that says it is '
    'an ad. Ads are for all ages (rated G) and are not personalised.';

/// Shown once the ad-free version is bought.
const String adFreeOwnedText =
    'Ads are off on this phone. Thank you for supporting the app. Bonus '
    'flowers are now free, up to 3 a day.';

/// The bundled photos come from Wikimedia Commons under free licences.
const String pictureCredit =
    'Photos: Wikimedia Commons contributors, under free licences that '
    'allow this use (CC0, public domain, CC BY, CC BY-SA). Each photo\'s '
    'author and licence are listed with the app\'s licences.';

/// The bundled voice comes from an Apache 2.0 model, credited here.
const String voiceCredit =
    'Voice: "Jaya", a Tamil voice of Indic Parler-TTS by AI4Bharat, '
    'IIT Madras, licensed Apache 2.0 '
    '(apache.org/licenses/LICENSE-2.0). Clips were made with it and '
    'trimmed and evened in loudness.';

/// Tells the grown-up which voice is speaking and why.
String phoneVoiceNote({required bool hasPhoneVoice, required bool usingPhone}) {
  if (!hasPhoneVoice) {
    return "This phone has no Tamil voice that works offline, so the app's own "
        "voice speaks. To add one, install Tamil voice data in the phone's "
        'text-to-speech settings, then open this page again.';
  }
  if (usingPhone) {
    return "On: the phone's own Tamil voice speaks, and works offline. The "
        "app's voice fills in if the phone cannot say something.";
  }
  return "Off: the app's own voice speaks. The phone's Tamil voice only fills "
      'in a word the app has no recording for.';
}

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
          // A grown-up may have added a Tamil voice to the phone since the
          // app started.
          unawaited(AppScope.read(context).checkPhoneVoice());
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
        section('Ads', [
          if (app.adsOff)
            Text(
              adFreeOwnedText,
              key: const Key('ad-free-owned'),
              style: text.bodyMedium,
            )
          else ...[
            Text(
              adsSummary,
              key: const Key('ads-summary'),
              style: text.bodyMedium,
            ),
            const SizedBox(height: 12),
            _AdFreeBuy(adFree: app.adFree),
          ],
          const SizedBox(height: 4),
          TextButton(
            key: const Key('ad-free-restore'),
            onPressed: app.adFree.busy ? null : app.adFree.restore,
            child: const Text('Restore purchase'),
          ),
          if (app.adFree.note != null)
            Text(
              app.adFree.note!,
              key: const Key('ad-free-note'),
              style: text.bodySmall,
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
            key: const Key('setting-phone-voice'),
            contentPadding: EdgeInsets.zero,
            title: const Text("Use the phone's Tamil voice"),
            subtitle: Text(
              phoneVoiceNote(
                hasPhoneVoice: app.speaker.phoneVoice != null,
                usingPhone: !app.settings.appVoice,
              ),
              key: const Key('phone-voice-note'),
            ),
            value: app.speaker.phoneVoice != null && !app.settings.appVoice,
            onChanged: app.speaker.phoneVoice == null
                ? null
                : (v) => app.updateSettings((s) => s.appVoice = !v),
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
          SwitchListTile(
            key: const Key('setting-bonus'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Bonus flowers'),
            subtitle: Text(
              app.adsOff
                  ? 'Up to 3 free bonus flowers a day in Kutti\'s corner.'
                  : 'Up to 3 a day in Kutti\'s corner, each after a short '
                        'video ad your child chooses to watch.',
            ),
            value: app.settings.bonusFlowers,
            onChanged: (v) => app.updateSettings((s) => s.bonusFlowers = v),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('reset-progress'),
            onPressed: () => _confirmReset(context, app),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Reset progress'),
          ),
        ]),
        section('Backup', const [_Backup()]),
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
            pictureCredit,
            key: const Key('picture-credit'),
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

/// Copies the garden to a code, and brings one back on a new phone.
class _Backup extends StatefulWidget {
  const _Backup();

  @override
  State<_Backup> createState() => _BackupState();
}

class _BackupState extends State<_Backup> {
  String note = '';

  Future<void> _copy() async {
    final text = makeBackupCode(AppScope.read(context).progress);
    try {
      await Clipboard.setData(ClipboardData(text: text));
    } on PlatformException {
      if (mounted) setState(() => note = 'The code could not be copied.');
      return;
    }
    if (mounted) {
      setState(
        () => note = 'Copied. Paste it somewhere safe, like your notes.',
      );
    }
  }

  /// Asks for the code in a dialog. Null when the grown-up cancels.
  Future<String?> _askForCode() {
    var code = '';
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Paste the backup code'),
        content: TextField(
          key: const Key('backup-code'),
          onChanged: (v) => code = v,
          minLines: 1,
          maxLines: 3,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Backup code',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('backup-code-next'),
            onPressed: () => Navigator.of(context).pop(code),
            child: const Text('Next'),
          ),
        ],
      ),
    );
  }

  Future<void> _restore() async {
    final app = AppScope.read(context);
    final code = await _askForCode();
    if (code == null || !mounted) return;
    final Progress backup;
    try {
      backup = readBackupCode(code);
    } on BackupException catch (e) {
      setState(
        () => note = switch (e.problem) {
          BackupProblem.damaged =>
            'That code is not complete. Copy all of it and try again.',
          BackupProblem.newerApp =>
            'That code is from a newer version of the app. Update the app '
                'on this phone first.',
        },
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this garden?'),
        content: Text(
          'The backup has ${backup.totalFlowers} flowers from letters. It '
          'replaces the garden on this phone, which has '
          '${app.progress.totalFlowers}. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('restore-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    app.restoreProgress(backup);
    setState(() => note = 'The garden is restored.');
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Moving to a new phone? Copy a code that holds your child\'s '
          'progress, then paste it here on the other phone. The code has no '
          'name in it, and the app does not send it anywhere.',
          style: text.bodyMedium,
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('backup-copy'),
          onPressed: _copy,
          icon: const Icon(Icons.copy_rounded),
          label: const Text('Copy backup code'),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('backup-restore'),
          onPressed: _restore,
          icon: const Icon(Icons.restore_rounded),
          label: const Text('Restore from code'),
        ),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(note, key: const Key('backup-note'), style: text.bodySmall),
        ],
      ],
    );
  }
}

/// The one-time purchase that turns ads off. Google Play shows the price in
/// the buyer's own currency.
class _AdFreeBuy extends StatelessWidget {
  const _AdFreeBuy({required this.adFree});

  final AdFree adFree;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final price = adFree.price;
    if (adFree.state != StoreState.ready || price == null) {
      return Text(
        adFree.state == StoreState.loading
            ? 'Checking Google Play for the ad-free version...'
            : 'The ad-free version can be bought when Google Play is '
                  'reachable.',
        key: const Key('ad-free-unavailable'),
        style: text.bodySmall,
      );
    }
    return FilledButton.icon(
      key: const Key('ad-free-buy'),
      onPressed: adFree.busy ? null : adFree.buy,
      icon: const Icon(Icons.block_rounded),
      label: Text('Remove ads for $price, one time'),
    );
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
