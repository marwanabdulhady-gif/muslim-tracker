import 'dart:math' as math;
import 'dart:typed_data';

/// Recordings are WAV: 16 kHz, mono, 16 bit, after a 44-byte header.
const voiceRate = 16000;
const wavHeaderBytes = 44;

Duration voiceDuration(int fileBytes) =>
    Duration(milliseconds: math.max(0, fileBytes - wavHeaderBytes) * 1000 ~/ (voiceRate * 2));

/// The header for [dataBytes] of sound.
Uint8List wavHeader(int dataBytes) {
  final h = ByteData(wavHeaderBytes);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      h.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  h.setUint32(4, 36 + dataBytes, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, 1, Endian.little);
  h.setUint32(24, voiceRate, Endian.little);
  h.setUint32(28, voiceRate * 2, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  h.setUint32(40, dataBytes, Endian.little);
  return h.buffer.asUint8List();
}

/// The samples of a recording, from -1 to 1.
Float32List wavSamples(Uint8List wav) {
  final n = math.max(0, wav.length - wavHeaderBytes) ~/ 2;
  final data = ByteData.sublistView(wav);
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = data.getInt16(wavHeaderBytes + i * 2, Endian.little) / 32768;
  }
  return out;
}

/// Cuts long recordings into pieces of at most [maxSeconds], each at the
/// quietest moment of the last [searchSeconds], so no word is cut in half.
List<Float32List> splitAtPauses(Float32List s, {int maxSeconds = 25, int searchSeconds = 10}) {
  const step = voiceRate ~/ 20, width = voiceRate ~/ 5;
  final out = <Float32List>[];
  var start = 0;
  while (s.length - start > maxSeconds * voiceRate) {
    final end = start + maxSeconds * voiceRate;
    var cut = end;
    var quietest = double.infinity;
    for (var at = end - searchSeconds * voiceRate; at + width <= end; at += step) {
      var sum = 0.0;
      for (var i = at; i < at + width; i++) {
        sum += s[i] * s[i];
      }
      if (sum < quietest) {
        quietest = sum;
        cut = at + width ~/ 2;
      }
    }
    out.add(Float32List.sublistView(s, start, cut));
    start = cut;
  }
  if (start < s.length) out.add(Float32List.sublistView(s, start));
  return out;
}

/// Notices when someone who was talking has stopped, from the loudness (dBFS)
/// of each moment.
class EndOfSpeech {
  final Duration pause;
  EndOfSpeech({this.pause = const Duration(milliseconds: 1800)});

  double _peak = -100;
  Duration? _quietSince;

  bool get heard => _peak > -42;

  /// True once [level] at [at] ends the sentence.
  bool add(double level, Duration at) {
    _peak = math.max(_peak, level);
    // A slammed door mustn't make normal talking count as silence.
    final quiet = level < math.min(_peak - 15, -25);
    if (!heard || !quiet) {
      _quietSince = null;
      return false;
    }
    _quietSince ??= at;
    return at - _quietSince! >= pause;
  }
}

String clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// What the phone should read aloud: no emoji, bullets or markdown.
String speakable(String text) => text
    .replaceAll(RegExp(r'[\u{1F000}-\u{1FAFF}\u{2190}-\u{2BFF}\u{FE0F}\u{200D}]', unicode: true), '')
    .replaceAll(RegExp(r'[*_#`•▍]'), '')
    .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
    .trim();
