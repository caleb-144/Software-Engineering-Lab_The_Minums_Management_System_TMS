import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Shows the loading screen (a tray of THE MINUM'S goodies + progress bar, in the style of a
/// food-ordering app) while the app starts, then fades into [child]. It stays for at least
/// [minimum] so the animation can play, and longer if the app is still loading.
class SplashGate extends StatefulWidget {
  final Widget child;
  final Duration minimum;
  const SplashGate(
      {super.key, required this.child, this.minimum = const Duration(milliseconds: 2800)});

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _timeUp = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.minimum, () {
      if (mounted) setState(() => _timeUp = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = context.select<AppState, bool>((s) => s.ready);
    final showApp = ready && _timeUp;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: showApp
          ? KeyedSubtree(key: const ValueKey('app'), child: widget.child)
          : _LoadingScreen(key: const ValueKey('loading'), done: ready),
    );
  }
}

const _messages = [
  'Loading deals and more…',
  'Pouring something fresh…',
  'Finding your nearest outlet…',
  'Almost ready…',
];

class _LoadingScreen extends StatefulWidget {
  final bool done;
  const _LoadingScreen({super.key, required this.done});

  @override
  State<_LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<_LoadingScreen> with TickerProviderStateMixin {
  // one loop = the items hop onto the tray one after another
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  late final AnimationController _progress =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  int _msg = 0;
  Timer? _msgTimer;

  @override
  void initState() {
    super.initState();
    _msgTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      if (mounted) setState(() => _msg = (_msg + 1) % _messages.length);
    });
  }

  @override
  void dispose() {
    _msgTimer?.cancel();
    _loop.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.cream,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 28),
            const Logo(height: 44),
            const Spacer(),
            SizedBox(
              height: 230,
              width: 300,
              child: AnimatedBuilder(
                animation: _loop,
                builder: (_, __) => CustomPaint(painter: _TrayPainter(_loop.value)),
              ),
            ),
            const SizedBox(height: 26),
            // message bubble
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Container(
                key: ValueKey(_msg),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration: BoxDecoration(
                  color: Brand.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Brand.line),
                  boxShadow: const [
                    BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 4))
                  ],
                ),
                child: Text(_messages[_msg],
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              ),
            ),
            const SizedBox(height: 22),
            // progress bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 56),
              child: AnimatedBuilder(
                animation: _progress,
                builder: (_, __) {
                  // eases towards 92%, and jumps to 100% as soon as the app is ready
                  final v = widget.done
                      ? 1.0
                      : Curves.easeOut.transform(_progress.value) * 0.92;
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: v,
                      minHeight: 10,
                      color: Brand.primary,
                      backgroundColor: Brand.line,
                    ),
                  );
                },
              ),
            ),
            const Spacer(flex: 2),
            const Text('Fresh  -  Sweet  -  Flavourful',
                style: TextStyle(
                    color: Brand.grey,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    fontSize: 12)),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

/// Draws a serving tray with a cup, a snack box and a dip cup that hop in one after another.
class _TrayPainter extends CustomPainter {
  final double t; // 0..1 loop
  _TrayPainter(this.t);

  // hop height of item [i]: each item bounces during its own third of the loop
  double _hop(int i) {
    final local = ((t - i * 0.18) % 1.0);
    if (local > 0.35) return 0;
    return math.sin(local / 0.35 * math.pi) * 18;
  }

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final dark = Paint()..color = const Color(0xFF1B1B1B);
    final mid = Paint()..color = const Color(0xFF6E6E6E);
    final light = Paint()..color = const Color(0xFFD9D9D9);
    final white = Paint()..color = Brand.white;
    final stroke = Paint()
      ..color = const Color(0xFF1B1B1B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // shadow
    c.drawOval(Rect.fromLTWH(w * 0.08, h * 0.86, w * 0.84, h * 0.1),
        Paint()..color = const Color(0x22000000));

    // tray (trapezoid, in perspective)
    final tray = Path()
      ..moveTo(w * 0.12, h * 0.58)
      ..lineTo(w * 0.88, h * 0.58)
      ..lineTo(w * 0.97, h * 0.84)
      ..lineTo(w * 0.03, h * 0.84)
      ..close();
    c.drawPath(tray, mid);
    c.drawPath(
        Path()
          ..moveTo(w * 0.17, h * 0.62)
          ..lineTo(w * 0.83, h * 0.62)
          ..lineTo(w * 0.9, h * 0.8)
          ..lineTo(w * 0.1, h * 0.8)
          ..close(),
        light);
    c.drawPath(tray, stroke);

    // --- cup with lid and straw (left)
    c.save();
    c.translate(w * 0.27, h * 0.66 - _hop(0));
    final cup = Path()
      ..moveTo(-28, -88)
      ..lineTo(28, -88)
      ..lineTo(20, 0)
      ..lineTo(-20, 0)
      ..close();
    c.drawPath(cup, white);
    c.drawPath(
        Path()
          ..moveTo(-25, -58)
          ..lineTo(25, -58)
          ..lineTo(22, -32)
          ..lineTo(-22, -32)
          ..close(),
        dark); // label band
    c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-32, -100, 32, -86), const Radius.circular(6)), dark);
    c.drawLine(const Offset(8, -100), const Offset(20, -128), stroke..strokeWidth = 5);
    stroke.strokeWidth = 3;
    c.drawPath(cup, stroke);
    c.restore();

    // --- snack box (middle) with bites sticking out
    c.save();
    c.translate(w * 0.54, h * 0.68 - _hop(1));
    for (var i = 0; i < 5; i++) {
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(-24 + i * 10.0, -78 - (i.isEven ? 6 : 0), 9, 40),
              const Radius.circular(3)),
          mid);
    }
    final box = Path()
      ..moveTo(-32, -52)
      ..lineTo(32, -52)
      ..lineTo(24, 0)
      ..lineTo(-24, 0)
      ..close();
    c.drawPath(box, dark);
    c.drawCircle(const Offset(0, -26), 9, white);
    c.drawPath(box, stroke);
    c.restore();

    // --- dip cup (right)
    c.save();
    c.translate(w * 0.8, h * 0.7 - _hop(2));
    final dip = Path()
      ..moveTo(-20, -38)
      ..lineTo(20, -38)
      ..lineTo(15, 0)
      ..lineTo(-15, 0)
      ..close();
    c.drawPath(dip, white);
    c.drawOval(const Rect.fromLTRB(-20, -44, 20, -32), mid);
    c.drawPath(dip, stroke);
    c.restore();
  }

  @override
  bool shouldRepaint(_TrayPainter old) => old.t != t;
}
