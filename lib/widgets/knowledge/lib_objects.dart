import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../data/docs/library.dart';
import '../../data/quran/quran_text.dart' show arabicDigits;
import '../../services/photos/photo_store.dart';
import '../illustrations/base.dart' show fillP, strokeP;
import '../illustrations/crayon_canvas.dart';

/// The ink colours library items are told apart by; kept with the objects.
const _libColours = [
  Color(0xFF2563EB), Color(0xFF0F766E), Color(0xFF9333EA), Color(0xFFD9467A), //
  Color(0xFFE59A12), Color(0xFF16A34A), Color(0xFF5B5FD6), Color(0xFF9C6B3C),
];
const _ink = Color(0xFF3B2A22), _paper = Color(0xFFFFF8E6), _cream = Color(0xFFF6EBD3), _wood = Color(0xFF8A5B38);

/// Whose photos the library's covers are kept with.
const libraryPhotos = 'library';

// ------------------------------------------------------------ links

/// The video's id in a YouTube link, if it is one.
String? youtubeVideo(String url) {
  final u = Uri.tryParse(url);
  if (u == null) return null;
  final host = u.host.replaceFirst('www.', '').replaceFirst('m.', '');
  if (host == 'youtu.be' && u.pathSegments.isNotEmpty) return u.pathSegments.first;
  if (host == 'youtube.com' && u.queryParameters['v'] != null) return u.queryParameters['v'];
  if (host == 'youtube.com' && u.pathSegments.length > 1 && (u.pathSegments.first == 'shorts' || u.pathSegments.first == 'live')) return u.pathSegments[1];
  return null;
}

/// The playlist's id in a YouTube link, if it has one.
String? youtubePlaylist(String url) {
  final u = Uri.tryParse(url);
  if (u == null || !u.host.contains('youtube.com')) return null;
  return u.queryParameters['list'];
}

/// A video's picture, straight from YouTube's own picture server.
String youtubeThumb(String id) => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

/// What YouTube says of a playlist without a key: its name and its picture.
/// It doesn't say how many videos are in it.
Future<({String title, String picture})?> youtubePlaylistCard(String url) async {
  try {
    final r = await http.get(Uri.https('www.youtube.com', '/oembed', {'url': url, 'format': 'json'})).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map;
    final pic = '${j['thumbnail_url'] ?? ''}';
    return (title: '${j['title'] ?? ''}', picture: pic.startsWith('https://') ? pic : '');
  } catch (_) {
    return null;
  }
}

/// Where a book's cover was found, to say so before it is used.
enum CoverSource { openLibrary, googleBooks }

/// A book's cover: from Open Library first, then Google Books, both free and
/// with no key. Google Books knows far more Arabic books.
Future<({String url, CoverSource from})?> findBookCover(String title, String author) async {
  if (await openLibraryCover(title, author) case final u?) return (url: u, from: CoverSource.openLibrary);
  if (await googleBooksCover(title, author) case final u?) return (url: u, from: CoverSource.googleBooks);
  return null;
}

/// A book's cover from Google Books, by title and author, with no key.
Future<String?> googleBooksCover(String title, String author) async {
  try {
    final q = 'intitle:$title${author.trim().isEmpty ? '' : ' inauthor:$author'}';
    final r = await http.get(Uri.https('www.googleapis.com', '/books/v1/volumes', {'q': q, 'maxResults': '5', 'fields': 'items/volumeInfo/imageLinks'})).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    for (final it in ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['items'] as List? ?? const [])) {
      final links = ((it as Map)['volumeInfo'] as Map?)?['imageLinks'] as Map?;
      final pic = '${links?['thumbnail'] ?? links?['smallThumbnail'] ?? ''}'.replaceFirst('http://', 'https://');
      if (pic.startsWith('https://')) return pic;
    }
  } catch (_) {}
  return null;
}

/// A book's cover from Open Library, free and with no key: by its ISBN if it
/// was typed, otherwise the first match for the title and author.
Future<String?> openLibraryCover(String title, String author) async {
  final digits = title.replaceAll(RegExp(r'[^0-9Xx]'), '');
  if (digits.length == 10 || digits.length == 13) return 'https://covers.openlibrary.org/b/isbn/$digits-M.jpg?default=false';
  try {
    final r = await http
        .get(Uri.https('openlibrary.org', '/search.json', {'title': title, if (author.trim().isNotEmpty) 'author': author, 'limit': '3', 'fields': 'cover_i'}))
        .timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return null;
    final docs = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['docs'] as List? ?? const [];
    for (final d in docs) {
      if ((d as Map)['cover_i'] case final int id) return 'https://covers.openlibrary.org/b/id/$id-M.jpg';
    }
  } catch (_) {}
  return null;
}

// ------------------------------------------------------------ covers

/// The item's cover: its photo, the picture found for it, or one drawn for it
/// with its name, when there is neither.
class LibCover extends ConsumerWidget {
  final LibItem item;
  final bool landscape; // a screen's picture, wider than tall
  const LibCover(this.item, {super.key, this.landscape = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drawn = _DrawnCover(item, landscape: landscape);
    final c = item.cover;
    if (c.startsWith('photo:')) {
      return FutureBuilder(
        future: ref.read(photoStoreProvider).read(libraryPhotos, c.substring(6)),
        builder: (context, snap) => snap.data == null ? drawn : Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true),
      );
    }
    if (c.startsWith('https://')) {
      return Image.network(c, fit: BoxFit.cover, errorBuilder: (context, error, stack) => drawn, loadingBuilder: (_, child, p) => p == null ? child : drawn);
    }
    return drawn;
  }
}

class _DrawnCover extends StatelessWidget {
  final LibItem item;
  final bool landscape;
  const _DrawnCover(this.item, {this.landscape = false});

  @override
  Widget build(BuildContext context) {
    final colour = Color.lerp(_libColours[item.color % _libColours.length], const Color(0xFFF1E3CC), 0.18)!;
    return CustomPaint(
      painter: _CoverPainter(colour, item.type),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: landscape ? 8 : 5, vertical: landscape ? 4 : 8),
        child: Center(
          child: MediaQuery.withNoTextScaling(
            child: LayoutBuilder(builder: (context, box) {
              // as large as lets every word fit whole on its line
              const base = TextStyle(fontFamily: 'Aref Ruqaa', fontFamilyFallback: ['Caveat'], fontWeight: FontWeight.w700, height: 1.25, color: Color(0xFFFFFBF0), shadows: [Shadow(color: Color(0x55000000), blurRadius: 2)]);
              final words = item.title.split(RegExp(r'\s+'));
              var size = 12.0;
              while (size > 7 &&
                  words.any((w) => (TextPainter(text: TextSpan(text: w, style: base.copyWith(fontSize: size)), textDirection: TextDirection.rtl)..layout()).width > box.maxWidth)) {
                size -= 0.5;
              }
              return Text(item.title, maxLines: landscape ? 2 : 4, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: base.copyWith(fontSize: size));
            }),
          ),
        ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  final Color colour;
  final LibType type;
  const _CoverPainter(this.colour, this.type);

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas, paper: _paper, ink: _ink, hand: 0);
    c.drawRect(Offset.zero & s, fillP(colour));
    // a stitched frame, and a little mark of what it is
    final r = Rect.fromLTWH(4, 4, s.width - 8, s.height - 8);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()
      ..color = const Color(0x99FFF3D6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);
    final at = Offset(s.width / 2, s.height - 11);
    final gold = fillP(const Color(0xFFE9C46A));
    if (type == LibType.book || type == LibType.course) {
      canvas.drawPath(Path()..addPolygon([at - const Offset(0, 4), at + const Offset(4, 0), at + const Offset(0, 4), at - const Offset(4, 0)], true), gold);
    } else {
      canvas.drawPath(Path()..addPolygon([at - const Offset(3, 4), at + const Offset(4, 0), at + const Offset(-3, 4)], true), gold);
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.colour != colour || old.type != type;
}

// ------------------------------------------------------------ objects

/// A library item as the thing it is, drawn like the room: a book standing
/// with its cover out, a course in a ring binder, a video on a small screen,
/// a playlist as a stack of screens with how many there are, and a podcast
/// as a cassette. [height] is its height; its width follows from what it is.
class LibObject extends StatelessWidget {
  final LibItem item;
  final double height;
  const LibObject(this.item, {super.key, required this.height});

  static double widthFor(LibType t, double h) => switch (t) {
        LibType.book => h * 0.7,
        LibType.course => h * 0.78,
        LibType.video => h * 1.25,
        LibType.playlist || LibType.series => h * 1.32,
        LibType.podcast => h * 1.38,
      };

  @override
  Widget build(BuildContext context) {
    final h = height, w = widthFor(item.type, h);
    final colour = _libColours[item.color % _libColours.length];
    final read = item.finished ? null : item.progress.clamp(0.0, 1.0);
    Widget face(Rect r, {bool landscape = false, double radius = 2}) => Positioned.fromRect(rect: r, child: ClipRRect(borderRadius: BorderRadius.circular(radius), child: LibCover(item, landscape: landscape)));
    final parts = switch (item.type) {
      LibType.book => [
          Positioned.fill(child: CustomPaint(painter: _BookPainter(colour, read))),
          face(Rect.fromLTWH(w * 0.12, 1, w * 0.84, h - 3)),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _RibbonOver(read, w * 0.8)))),
        ],
      LibType.course => [
          Positioned.fill(child: CustomPaint(painter: _BinderPainter(colour))),
          face(Rect.fromLTWH(w * 0.2, h * 0.08, w * 0.62, h * 0.84)),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _RingsPainter()))),
        ],
      LibType.video => [
          Positioned.fill(child: CustomPaint(painter: const _ScreenPainter(back: 0))),
          face(Rect.fromLTWH(w * 0.08, h * 0.07, w * 0.84, h * 0.62), landscape: true),
          Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _PlayPainter(Offset(w / 2, h * 0.38), h * 0.12, watched: item.done >= 1)))),
        ],
      LibType.playlist || LibType.series => [
          Positioned.fill(child: CustomPaint(painter: const _ScreenPainter(back: 2))),
          face(Rect.fromLTWH(w * 0.04, h * 0.2, w * 0.76, h * 0.52), landscape: true),
          Positioned(
            right: 0,
            top: 0,
            child: _Count('${_n(context, item.done)}/${_n(context, item.total)}', colour),
          ),
        ],
      LibType.podcast => [
          Positioned.fill(child: CustomPaint(painter: _CassettePainter(colour))),
          face(Rect.fromLTWH(w * 0.1, h * 0.1, w * 0.8, h * 0.3), landscape: true),
        ],
    };
    return SizedBox(width: w, height: h, child: Stack(clipBehavior: Clip.none, children: parts));
  }

  static String _n(BuildContext context, int v) => Directionality.of(context) == TextDirection.rtl ? arabicDigits(v) : '$v';
}

class _Count extends StatelessWidget {
  final String text;
  final Color colour;
  const _Count(this.text, this.colour);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        decoration: BoxDecoration(color: _cream, borderRadius: BorderRadius.circular(8), border: Border.all(color: colour.withValues(alpha: 0.7))),
        child: MediaQuery.withNoTextScaling(child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: colour, height: 1.1))),
      );
}

/// A book standing, its pages showing at the side and its back cover behind.
class _BookPainter extends CustomPainter {
  final Color colour;
  final double? read;
  const _BookPainter(this.colour, this.read);

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas, paper: _paper, ink: _ink, hand: 0);
    final w = s.width, h = s.height;
    // the back cover and the pages, seen just past the front one
    c.drawRect(Rect.fromLTWH(w * 0.02, 3, w * 0.9, h - 3), fillP(Color.lerp(colour, Colors.black, 0.25)!));
    c.drawRect(Rect.fromLTWH(w * 0.07, 2, w * 0.1, h - 4), fillP(const Color(0xFFFFFBEF)));
    for (var y = 6.0; y < h - 4; y += 4) {
      canvas.drawLine(Offset(w * 0.08, y), Offset(w * 0.16, y), strokeP(const Color(0x33000000), 0.6));
    }
    c.drawRect(Rect.fromLTWH(w * 0.12, 0, w * 0.86, h - 1), fillP(colour));
    canvas.drawRect(Rect.fromLTWH(w * 0.12, 0, w * 0.86, h - 1), strokeP(_ink.withValues(alpha: 0.5), 1));
  }

  @override
  bool shouldRepaint(_BookPainter old) => old.colour != colour || old.read != read;
}

/// The reading ribbon, hanging out under the book as far as it's been read.
class _RibbonOver extends CustomPainter {
  final double? read;
  final double x;
  const _RibbonOver(this.read, this.x);

  @override
  void paint(Canvas canvas, Size s) {
    final part = read;
    if (part == null || part <= 0) return;
    final end = s.height + 4 + 10 * part;
    canvas.drawPath(Path()..addPolygon([Offset(x - 3.5, s.height - 4), Offset(x + 3.5, s.height - 4), Offset(x + 3.5, end), Offset(x, end - 4), Offset(x - 3.5, end)], true), Paint()..color = const Color(0xFFD9584F));
  }

  @override
  bool shouldRepaint(_RibbonOver old) => old.read != read || old.x != x;
}

/// A course: a ring binder with coloured tabs for its lessons.
class _BinderPainter extends CustomPainter {
  final Color colour;
  const _BinderPainter(this.colour);

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas, paper: _paper, ink: _ink, hand: 0);
    final w = s.width, h = s.height;
    const tabs = [Color(0xFFE2AC48), Color(0xFF6F93B0), Color(0xFFB8564B)];
    for (var i = 0; i < 3; i++) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.84, h * (0.18 + i * 0.22), w * 0.15, h * 0.14), const Radius.circular(3)), fillP(tabs[i]));
    }
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w * 0.88, h), const Radius.circular(4)), fillP(colour));
    c.drawRect(Rect.fromLTWH(w * 0.17, h * 0.06, w * 0.68, h * 0.88), fillP(const Color(0xFFFFFBEF)));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w * 0.88, h), const Radius.circular(4)), strokeP(_ink.withValues(alpha: 0.5), 1));
  }

  @override
  bool shouldRepaint(_BinderPainter old) => old.colour != colour;
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter();
  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 0; i < 4; i++) {
      final y = s.height * (0.18 + i * 0.21);
      canvas.drawArc(Rect.fromCenter(center: Offset(s.width * 0.17, y), width: s.width * 0.18, height: s.height * 0.08), math.pi * 0.5, math.pi * 1.6, false,
          strokeP(const Color(0xFF9AA3AD), 2.2)..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => false;
}

/// A small screen on its foot; [back] more stand behind it, for a playlist.
class _ScreenPainter extends CustomPainter {
  final int back;
  const _ScreenPainter({required this.back});

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas, paper: _paper, ink: _ink, hand: 0);
    final w = s.width, h = s.height;
    const frame = Color(0xFF4A4038);
    if (back == 0) {
      c
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h * 0.76), const Radius.circular(6)), fillP(frame))
        ..drawRect(Rect.fromLTWH(w * 0.44, h * 0.76, w * 0.12, h * 0.12), fillP(_wood))
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.26, h * 0.86, w * 0.48, h * 0.1), const Radius.circular(3)), fillP(_wood));
      return;
    }
    // the ones behind first, each a step up and along
    for (var i = back; i >= 1; i--) {
      final dx = w * 0.07 * i, dy = -h * 0.09 * i;
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(dx, h * 0.16 + dy, w * 0.84, h * 0.6), const Radius.circular(5)), fillP(Color.lerp(frame, _cream, 0.2 * i)!));
    }
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, h * 0.16, w * 0.84, h * 0.6), const Radius.circular(5)), fillP(frame));
    c
      ..drawRect(Rect.fromLTWH(w * 0.36, h * 0.76, w * 0.1, h * 0.1), fillP(_wood))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.2, h * 0.85, w * 0.44, h * 0.1), const Radius.circular(3)), fillP(_wood));
  }

  @override
  bool shouldRepaint(_ScreenPainter old) => old.back != back;
}

class _PlayPainter extends CustomPainter {
  final Offset at;
  final double r;
  final bool watched;
  const _PlayPainter(this.at, this.r, {this.watched = false});

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawCircle(at, r, Paint()..color = const Color(0xCCFFFBF0));
    if (watched) {
      canvas.drawPath(
          Path()
            ..moveTo(at.dx - r * 0.45, at.dy)
            ..lineTo(at.dx - r * 0.1, at.dy + r * 0.38)
            ..lineTo(at.dx + r * 0.5, at.dy - r * 0.35),
          strokeP(const Color(0xFF16A34A), r * 0.28)..strokeCap = StrokeCap.round);
      return;
    }
    canvas.drawPath(Path()..addPolygon([at + Offset(-r * 0.32, -r * 0.45), at + Offset(r * 0.5, 0), at + Offset(-r * 0.32, r * 0.45)], true), Paint()..color = const Color(0xFFB8564B));
  }

  @override
  bool shouldRepaint(_PlayPainter old) => old.at != at || old.r != r || old.watched != watched;
}

/// A podcast: a cassette, its name on the label and its two reels turning.
class _CassettePainter extends CustomPainter {
  final Color colour;
  const _CassettePainter(this.colour);

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas, paper: _paper, ink: _ink, hand: 0);
    final w = s.width, h = s.height;
    c
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), const Radius.circular(6)), fillP(colour))
      ..drawRect(Rect.fromLTWH(w * 0.08, h * 0.08, w * 0.84, h * 0.34), fillP(_cream))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.22, h * 0.5, w * 0.56, h * 0.26), Radius.circular(h * 0.13)), fillP(const Color(0xFF3A2E26)));
    for (final x in [w * 0.34, w * 0.66]) {
      c.drawCircle(Offset(x, h * 0.63), h * 0.1, fillP(_cream));
      canvas.drawCircle(Offset(x, h * 0.63), h * 0.035, Paint()..color = const Color(0xFF3A2E26));
    }
    c.drawPath(Path()..addPolygon([Offset(w * 0.2, h), Offset(w * 0.28, h * 0.84), Offset(w * 0.72, h * 0.84), Offset(w * 0.8, h)], true), fillP(Color.lerp(colour, Colors.black, 0.2)!));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), const Radius.circular(6)), strokeP(_ink.withValues(alpha: 0.5), 1));
  }

  @override
  bool shouldRepaint(_CassettePainter old) => old.colour != colour;
}
