import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/recitation.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';

/// Lightest recitation: stream one surah from mp3quran.net.
/// No audio in the APK, no downloads, no background service.
/// Grandmother test: one big play button, three short-surah chips first.
class RecitationCard extends StatefulWidget {
  const RecitationCard({super.key});

  @override
  State<RecitationCard> createState() => _RecitationCardState();
}

class _RecitationCardState extends State<RecitationCard> {
  AudioPlayer? _player;
  int _reciter = 0;
  int _surah = 1;
  bool _loading = false;
  bool _playing = false;
  String? _error;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    final l10n = AppLocalizations.of(context);
    if (_playing) {
      await _player?.pause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final player = _player ??= AudioPlayer();
      final url = surahUrl(defaultReciters[_reciter], _surah);
      await player.setUrl(url);
      await player.play();
      HapticFeedback.selectionClick();
      if (mounted) {
        setState(() {
          _playing = true;
          _loading = false;
        });
      }
      player.playerStateStream.listen((s) {
        if (!mounted) return;
        final playing = s.playing;
        if (playing != _playing) setState(() => _playing = playing);
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _playing = false;
          _error = l10n.get('recitationNeedsNet');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = Localizations.localeOf(context).languageCode;
    final surah = surahById(_surah);

    return SketchBorder(
      color: p.border,
      width: 1.4,
      seed: 33,
      fill: p.card,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.get('recitationTitle'),
              style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.get('recitationSub'),
              style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.35),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < defaultReciters.length; i++)
                  ChoiceChip(
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      child: Text(defaultReciters[i].name(lang)),
                    ),
                    selected: _reciter == i,
                    onSelected: (_) => setState(() {
                      _reciter = i;
                      _playing = false;
                    }),
                    selectedColor: p.highlighter,
                    labelStyle: context.text.labelLarge?.copyWith(
                      color: _reciter == i ? p.pen : p.ink,
                      fontWeight: _reciter == i ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final id in shortSurahs)
                  ChoiceChip(
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                      child: Text(surahById(id).name(lang)),
                    ),
                    selected: _surah == id,
                    onSelected: (_) => setState(() {
                      _surah = id;
                      _playing = false;
                    }),
                    selectedColor: p.highlighter,
                    labelStyle: context.text.labelLarge?.copyWith(
                      color: _surah == id ? p.pen : p.ink,
                      fontWeight: _surah == id ? FontWeight.w800 : FontWeight.w500,
                    ),
                  ),
                ActionChip(
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    child: Text(l10n.get('recitationMore')),
                  ),
                  onPressed: () => _pickSurah(context, lang),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                backgroundColor: p.pen,
                foregroundColor: p.card,
                textStyle: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              onPressed: _loading ? null : _toggle,
              icon: _loading
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: p.card),
                    )
                  : Icon(_playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 30),
              label: Text(
                _playing
                    ? l10n.get('recitationPause')
                    : '${l10n.get('recitationPlay')} — ${surah.name(lang)}',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: context.text.bodyMedium?.copyWith(color: p.margin)),
            ],
            const SizedBox(height: 6),
            Text(
              l10n.get('recitationNeedsNetNote'),
              style: context.text.bodySmall?.copyWith(color: p.muted),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickSurah(BuildContext context, String lang) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: context.palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheet) => SafeArea(
        child: ListView.builder(
          itemCount: builtinSurahs.length,
          itemBuilder: (c, i) {
            final s = builtinSurahs[i];
            return ListTile(
              minTileHeight: 52,
              title: Text('${s.id}. ${s.name(lang)}', style: context.text.titleMedium),
              selected: s.id == _surah,
              onTap: () => Navigator.pop(sheet, s.id),
            );
          },
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _surah = picked;
        _playing = false;
      });
    }
  }
}
