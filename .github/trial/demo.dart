import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MaterialApp(debugShowCheckedModeBanner: false, home: Directionality(textDirection: TextDirection.rtl,
      child: PlatformDispatcher.instance.defaultRouteName == '/video' ? const Video() : const Chat())));
}
class Chat extends StatelessWidget {
  const Chat({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xFFECE5DA),
      appBar: AppBar(title: GestureDetector(onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Video())), child: const Text('شات')), backgroundColor: const Color(0xFF3B6E8F), foregroundColor: Colors.white),
      body: SafeArea(child: Column(children: [
        Expanded(child: ListView(reverse: true, padding: const EdgeInsets.all(16), children: [
          for (final (me, t) in const [(false, 'هنتقابل الساعة كام؟'), (true, 'تمام إن شاء الله'), (false, 'النهارده بعد الشغل؟'), (true, 'وعليكم السلام، الحمد لله'), (false, 'السلام عليكم، عامل إيه؟')])
            Align(alignment: me ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                child: Container(margin: const EdgeInsets.all(6), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: me ? const Color(0xFFD5EBC8) : Colors.white, borderRadius: BorderRadius.circular(14)), child: Text(t, style: const TextStyle(fontSize: 18)))),
        ])),
        const Padding(padding: EdgeInsets.all(8), child: TextField(decoration: InputDecoration(hintText: 'اكتب رسالة', filled: true, fillColor: Colors.white, border: OutlineInputBorder()))),
      ])));
}
class Video extends StatefulWidget {
  const Video({super.key});
  @override
  State<Video> createState() => _V();
}
class _V extends State<Video> with SingleTickerProviderStateMixin {
  late final a = AnimationController(vsync: this, duration: const Duration(seconds: 20))..repeat();
  @override
  void initState() { super.initState(); Future.delayed(const Duration(seconds: 6), () => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)); }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.black, body: AnimatedBuilder(animation: a, builder: (_, __) => CustomPaint(size: Size.infinite, painter: _P(a.value))));
}
class _P extends CustomPainter {
  final double t; _P(this.t);
  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF20356B), Color(0xFFE58A5B)]).createShader(Offset.zero & s));
    c.drawCircle(Offset(s.width * .5, s.height * (.6 - .15 * t)), 60, Paint()..color = const Color(0xFFFFE3A0));
    for (var i = 0; i < 3; i++) {
      final p = Path()..moveTo(-200, s.height);
      for (var x = -200.0; x < s.width + 400; x += 160) { final d = x - (t * 160 * (i + 1)); p.lineTo(d, s.height * (.62 + i * .1)); p.lineTo(d + 80, s.height * (.56 + i * .1)); }
      p.lineTo(s.width + 200, s.height); c.drawPath(p, Paint()..color = Color.lerp(const Color(0xFF6B4A78), const Color(0xFF1B1A38), i / 2)!);
    }
    c.drawRect(Rect.fromLTWH(20, s.height - 40, (s.width - 40) * t, 5), Paint()..color = Colors.red);
  }
  @override
  bool shouldRepaint(_P o) => true;
}
