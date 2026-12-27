import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'adhan.dart';

/// The notebook's sounds, from quietest to loudest.
enum PaperSound {
  /// A pencil scratch while typing.
  write,

  /// Fingers brushing the paper: any ordinary tap.
  rustle,

  /// A pen tick.
  check,

  /// A slip of paper lifted or crumpled: sheets and hidden notes.
  crinkle,

  /// A page being turned.
  page,

  // What the coach does (see soundOf); each lasts no longer than the move.

  /// It lands on the page.
  land,

  /// A few sips of water.
  drink,

  /// Watering the plants.
  pour,

  /// Its hands, clapping or meeting yours.
  clap,

  /// The broom.
  sweep,

  /// The toothbrush.
  brush,

  /// Running feet.
  steps,

  /// Writing a line.
  scribble,

  /// Its clothes, when it hugs or stretches.
  cloth,
}

/// Plays short, very light sounds on Android (see PaperSounds.kt); silent
/// elsewhere, and in a [QuietPlace]. The sounds are made by
/// tool/make_sounds.py.
class PaperSounds {
  static const _ch = MethodChannel('korrasti/sounds');
  static const settingKey = 'paperSounds';

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get enabled => Hive.isBoxOpen('settings') && Hive.box('settings').get(settingKey, defaultValue: true) as bool;

  /// Counts what was asked for, so a tap knows if it already made a sound.
  static int played = 0;
  /// Silent while the microphone is recording.
  static bool muted = false;

  /// The [QuietPlace]s open now.
  static final _quiet = <Object>{};
  static bool get quiet => _quiet.isNotEmpty;
  static DateTime _lastWrite = DateTime(0);

  static void play(PaperSound sound) {
    if (sound == PaperSound.write) {
      // Fast typing sounds like steady writing, not a rattle.
      final now = DateTime.now();
      if (now.difference(_lastWrite) < const Duration(milliseconds: 110)) return;
      _lastWrite = now;
    }
    played++;
    if (muted || quiet || !supported || !enabled || Adhan.sounding.value != null) return;
    _ch.invokeMethod<void>('play', sound.name).catchError((Object e) => debugPrint('sound: $e'));
  }

  /// Recorded without a sound: an act of worship.
  static void silently() => played++;

  /// Runs a tap's action, with a light rustle unless it made its own sound.
  static void tap(VoidCallback action) {
    final before = played;
    action();
    if (played == before) play(PaperSound.rustle);
  }
}

final paperSoundsProvider = StateNotifierProvider<PaperSoundsNotifier, bool>((ref) => PaperSoundsNotifier());

class PaperSoundsNotifier extends StateNotifier<bool> {
  PaperSoundsNotifier() : super(PaperSounds.enabled);

  void set(bool on) {
    state = on;
    Hive.box('settings').put(PaperSounds.settingKey, on);
  }
}

/// While it's on, no sound effect is heard: prayer, Quran and adhkar.
class QuietPlace extends StatefulWidget {
  final bool on;
  final Widget child;
  const QuietPlace({super.key, this.on = true, required this.child});

  @override
  State<QuietPlace> createState() => _QuietPlaceState();
}

class _QuietPlaceState extends State<QuietPlace> {
  void _set(bool on) => on ? PaperSounds._quiet.add(this) : PaperSounds._quiet.remove(this);

  @override
  void initState() {
    super.initState();
    _set(widget.on);
  }

  @override
  void didUpdateWidget(QuietPlace old) {
    super.didUpdateWidget(old);
    _set(widget.on);
  }

  @override
  void dispose() {
    _set(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Turns the page for a new screen and lifts a slip of paper for a sheet or
/// dialog. Also tells screens when they are back on top.
class PaperRouteObserver extends RouteObserver<ModalRoute<void>> {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    if (previousRoute != null) _sound(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _sound(route);
  }

  void _sound(Route<dynamic> route) => PaperSounds.play(route is PageRoute ? PaperSound.page : PaperSound.crinkle);
}

final paperRoutes = PaperRouteObserver();

/// Pencil scratches while the user types in any field below it (never for
/// passwords).
class WritingSounds extends StatefulWidget {
  final Widget child;
  const WritingSounds({super.key, required this.child});

  @override
  State<WritingSounds> createState() => _WritingSoundsState();
}

class _WritingSoundsState extends State<WritingSounds> {
  TextEditingController? _field;
  int _length = 0;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocus);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocus);
    _field?.removeListener(_onText);
    super.dispose();
  }

  void _onFocus() {
    final editable = FocusManager.instance.primaryFocus?.context?.findAncestorStateOfType<EditableTextState>();
    final next = editable == null || editable.widget.obscureText ? null : editable.widget.controller;
    if (identical(next, _field)) return;
    _field?.removeListener(_onText);
    _field = next?..addListener(_onText);
    _length = next?.text.length ?? 0;
  }

  void _onText() {
    final length = _field!.text.length;
    if (length > _length) PaperSounds.play(PaperSound.write);
    _length = length;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
