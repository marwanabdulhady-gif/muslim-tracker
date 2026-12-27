import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// A photo's pixels, four bytes each.
class Pixels {
  final int width, height;
  final Uint8List rgba;
  const Pixels(this.width, this.height, this.rgba);
}

const _inset = 0.08;
const _whole = [Offset(_inset, _inset), Offset(1 - _inset, _inset), Offset(1 - _inset, 1 - _inset), Offset(_inset, 1 - _inset)];

/// Where the sheet's corners seem to be in [photo], from 0 to 1, going round
/// from the top left. The brightest large patch is taken for the paper; when
/// there isn't a clear one, it's nearly the whole photo.
List<Offset> paperCorners(Pixels photo) {
  const n = 96;
  final light = Float64List(n * n), count = List.filled(256, 0);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final px = (x + 0.5) * photo.width ~/ n, py = (y + 0.5) * photo.height ~/ n, i = (py * photo.width + px) * 4;
      final r = photo.rgba[i], g = photo.rgba[i + 1], b = photo.rgba[i + 2];
      // paper is bright and without colour; a wooden table is neither
      final v = (math.min(r, math.min(g, b)) * 0.7 + (r + g + b) * 0.1).clamp(0, 255);
      light[y * n + x] = v.toDouble();
      count[v.floor()]++;
    }
  }
  // the threshold that parts light from dark best
  var sum = 0.0, best = 0.0, cut = 128;
  for (var i = 0; i < 256; i++) {
    sum += i * count[i];
  }
  var below = 0, belowSum = 0.0;
  for (var i = 0; i < 256; i++) {
    below += count[i];
    belowSum += i * count[i];
    final above = n * n - below;
    if (below == 0 || above == 0) continue;
    final gap = belowSum / below - (sum - belowSum) / above, v = below * above * gap * gap;
    if (v > best) (best, cut) = (v, i);
  }
  // the largest patch of light
  final seen = Uint8List(n * n);
  var patch = const <int>[];
  for (var s = 0; s < n * n; s++) {
    if (seen[s] == 1 || light[s] <= cut) continue;
    final found = <int>[s];
    seen[s] = 1;
    for (var k = 0; k < found.length; k++) {
      final at = found[k], x = at % n;
      for (final to in [if (x > 0) at - 1, if (x < n - 1) at + 1, if (at >= n) at - n, if (at < n * (n - 1)) at + n]) {
        if (seen[to] == 1 || light[to] <= cut) continue;
        seen[to] = 1;
        found.add(to);
      }
    }
    if (found.length > patch.length) patch = found;
  }
  if (patch.length < n * n * 0.12) return _whole;
  Offset far(double Function(double x, double y) by) {
    var at = patch.first, most = double.negativeInfinity;
    for (final p in patch) {
      final v = by((p % n).toDouble(), (p ~/ n).toDouble());
      if (v > most) (most, at) = (v, p);
    }
    return Offset((at % n + 0.5) / n, (at ~/ n + 0.5) / n);
  }

  final corners = [far((x, y) => -x - y), far((x, y) => x - y), far((x, y) => x + y), far((x, y) => y - x)];
  return paperArea(corners) > 0.1 ? corners : _whole;
}

double paperArea(List<Offset> c) {
  var a = 0.0;
  for (var i = 0; i < 4; i++) {
    final p = c[i], q = c[(i + 1) % 4];
    a += p.dx * q.dy - q.dx * p.dy;
  }
  return a.abs() / 2;
}

/// The sheet between [corners] lying flat, with its paper made white. [most]
/// is its longer side.
Pixels flatten(Pixels photo, List<Offset> corners, {int most = 900}) {
  final c = [for (final o in corners) Offset(o.dx * photo.width, o.dy * photo.height)];
  final wide = ((c[1] - c[0]).distance + (c[2] - c[3]).distance) / 2, high = ((c[3] - c[0]).distance + (c[2] - c[1]).distance) / 2;
  final k = most / math.max(wide, high), w = math.max(16, (wide * k).round()), h = math.max(16, (high * k).round());
  // from the unit square to the corners
  final d1 = c[1] - c[2], d2 = c[3] - c[2], s = c[0] - c[1] + c[2] - c[3], det = d1.dx * d2.dy - d2.dx * d1.dy;
  final g = det.abs() < 1e-6 ? 0.0 : (s.dx * d2.dy - d2.dx * s.dy) / det, q = det.abs() < 1e-6 ? 0.0 : (d1.dx * s.dy - s.dx * d1.dy) / det;
  final a = c[1] - c[0] + c[1] * g, b = c[3] - c[0] + c[3] * q, out = Uint8List(w * h * 4), src = photo.rgba;
  final tones = [List.filled(256, 0), List.filled(256, 0), List.filled(256, 0)];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final u = (x + 0.5) / w, v = (y + 0.5) / h, z = g * u + q * v + 1;
      final px = ((a.dx * u + b.dx * v + c[0].dx) / z - 0.5).clamp(0.0, photo.width - 1.001), py = ((a.dy * u + b.dy * v + c[0].dy) / z - 0.5).clamp(0.0, photo.height - 1.001);
      final x0 = px.floor(), y0 = py.floor(), fx = px - x0, fy = py - y0, i = (y0 * photo.width + x0) * 4, down = photo.width * 4, o = (y * w + x) * 4;
      for (var n = 0; n < 3; n++) {
        final top = src[i + n] * (1 - fx) + src[i + n + 4] * fx, low = src[i + n + down] * (1 - fx) + src[i + n + down + 4] * fx;
        final t = (top * (1 - fy) + low * fy).round();
        out[o + n] = t;
        tones[n][t]++;
      }
      out[o + 3] = 255;
    }
  }
  // most of a sheet is bare paper: its tone becomes white
  for (var n = 0; n < 3; n++) {
    var left = w * h * 0.3, t = 255;
    while (t > 90 && (left -= tones[n][t]) > 0) {
      t--;
    }
    final up = 250 / t;
    for (var i = n; i < out.length; i += 4) {
      out[i] = math.min(255, (out[i] * up).round());
    }
  }
  return Pixels(w, h, out);
}
