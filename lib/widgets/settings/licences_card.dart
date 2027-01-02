import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../ui/cards.dart';

/// Where the exact source of the coach's reading program comes from: the
/// fork published with the voice, at the revision the app is built from.
const espeakSource =
    'https://huggingface.co/oddadmix/tiny-voca-neural-egyptian-code-switching/resolve/608ae27657690b44f18559a44f68b743e7c5604e/espeak-ng-arz.tar.gz';

const _fonts = ['Amiri', 'ArefRuqaa', 'Caveat', 'Kalam', 'Marhey', 'PatrickHand'];

/// Adds the licences of what the app carries besides its Dart packages to
/// Flutter's list of licences.
void registerAppLicences() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['espeak-ng (Egyptian Arabic fork)'], await rootBundle.loadString('assets/licenses/GPL-3.0.txt'));
    yield LicenseEntryWithLineBreaks(['espeak-ng: how ونس builds it'], await rootBundle.loadString('assets/licenses/espeak-ng-build.txt'));
    yield LicenseEntryWithLineBreaks(['tiny-voca Egyptian voice', 'Cohere Transcribe Arabic'], await rootBundle.loadString('assets/licenses/Apache-2.0.txt'));
    yield LicenseEntryWithLineBreaks(['ONNX Runtime'], await rootBundle.loadString('assets/licenses/ONNX-Runtime-MIT.txt'));
    yield LicenseEntryWithLineBreaks(['Chaquopy'], await rootBundle.loadString('assets/licenses/Chaquopy-MIT.txt'));
    yield LicenseEntryWithLineBreaks(['Python 3.12'], await rootBundle.loadString('assets/licenses/Python-3.12.txt'));
    for (final f in _fonts) {
      yield LicenseEntryWithLineBreaks(['$f font'], await rootBundle.loadString('assets/fonts/SIL-OFL-$f.txt'));
    }
  });
}

/// In settings: what the app is made with, and the licences that come with it.
class LicencesCard extends StatelessWidget {
  final int index;
  const LicencesCard({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final line = context.text.bodyMedium?.copyWith(color: p.ink, height: 1.5);
    final small = context.text.bodySmall?.copyWith(color: p.muted, height: 1.45);
    Widget credit(String key) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(l10n.get(key), style: line));
    Widget link(String key, VoidCallback onTap) => TextButton(
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6), visualDensity: VisualDensity.compact),
          onPressed: onTap,
          child: Text(l10n.get(key), style: context.text.labelLarge?.copyWith(color: p.pen)),
        );
    return SectionCard(
      index: index,
      title: l10n.get('licTitle'),
      subtitle: l10n.get('licSub'),
      emoji: '📖',
      color: p.pen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        credit('licQuran'),
        credit('licVoice'),
        credit('licEspeak'),
        Wrap(spacing: 2, children: [
          link('licReadGpl', () => _text(context, 'GNU GPL 3.0', 'assets/licenses/GPL-3.0.txt')),
          link('licSource', () => launchUrl(Uri.parse(espeakSource), mode: LaunchMode.externalApplication)),
          link('licBuild', () => _text(context, l10n.get('licBuild'), 'assets/licenses/espeak-ng-build.txt')),
        ]),
        const SizedBox(height: 6),
        credit('licSpeech'),
        credit('licFonts'),
        credit('licCovers'),
        credit('licRuntime'),
        Text(l10n.get('licRest'), style: small),
        const SizedBox(height: 4),
        link('licAll', () => showLicensePage(context: context, applicationName: 'ونس')),
      ]),
    );
  }

  static Future<void> _text(BuildContext context, String title, String asset) async {
    final text = await rootBundle.loadString(asset);
    if (!context.mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (c) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, height: 1.4)),
          ),
        ),
      ),
    ));
  }
}
