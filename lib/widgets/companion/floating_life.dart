import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/rest_plant.dart';
import '../garden/plan_plants.dart' show drawPot;
import '../illustrations/crayon_canvas.dart';
import '../illustrations/habit_icons.dart' show heartMark;
import 'floating_acts.dart' show cutOut;
import 'floating_arc.dart' show FloatingName;
import 'floating_paper.dart' show FloatingSlip;

/// How much the coach over other apps does by itself (see FloatingLife.kt,
/// which knows these names and how often each one speaks).
enum Liveliness { lively, calm, still }

/// After how many minutes on the phone it asks to turn it over.
const phoneTimes = [30, 40, 60];

/// The user's choice, kept on this phone.
class FloatingLifePrefs {
  final Liveliness lives;
  final int after;
  const FloatingLifePrefs({this.lives = Liveliness.lively, this.after = 40});

  static Box get _box => Hive.box('settings');

  static FloatingLifePrefs load() => FloatingLifePrefs(
        lives: Liveliness.values.asNameMap()[_box.get('floatingLively')] ?? Liveliness.lively,
        after: _box.get('floatingAfter') as int? ?? 40,
      );

  void save() => _box.putAll({'floatingLively': lives.name, 'floatingAfter': after});
}

/// What it says by itself, by the names the phone knows them by.
Map<String, String> lifeWords(AppLocalizations l10n, {required bool her}) => {
      for (final key in const ['search', 'missed', 'step', 'late', 'seed', 'leaf', 'grown', 'water', 'family', 'stretch']) 'life_$key': l10n.get('life_$key', her: her),
      for (final p in fardPrayers) 'life_wudu_$p': l10n.fmt('life_wudu', {'p': l10n.get(p)}),
      'flip_yes': l10n.get('lifeFlipYes'),
      'flip_later': l10n.get('lifeFlipLater'),
    };

/// Those words on slips of paper.
Map<String, (Widget, Size)> lifePictures(AppLocalizations l10n, {required bool her}) => {
      for (final MapEntry(:key, :value) in lifeWords(l10n, her: her).entries)
        key: key.startsWith('flip_')
            ? (FloatingSlip(value), FloatingSlip.most)
            : (FloatingName(value, roomy: true), const Size(300, 46)),
    };

/// The pot with the plant of rest, and the heart that goes up from it.
const floatingPotSize = Size(66, 82);

Future<Uint8List> _small(Size size, double ratio, void Function(Canvas c) draw) async {
  final recorder = ui.PictureRecorder(), canvas = Canvas(recorder)..scale(ratio);
  draw(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage((size.width * ratio).round(), (size.height * ratio).round());
  picture.dispose();
  return cutOut(image, ratio, edge: 1.8);
}

Future<Uint8List> drawRestPot(int leaves, {required double ratio}) =>
    _small(floatingPotSize, ratio, (c) => drawPot(CrayonCanvas(c, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0), const Offset(33, 78), 38, RestPlant.clay, growth: RestPlant.growthOf(leaves)));

Future<Uint8List> drawHeart({required double ratio}) =>
    _small(const Size.square(24), ratio, (c) => heartMark(c, const Offset(12, 12), 8, const Color(0xFFDC5B62), const Color(0xFF7C2A33)));
