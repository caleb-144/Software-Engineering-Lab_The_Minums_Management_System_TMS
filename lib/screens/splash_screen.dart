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

/// Cup-filling loader: a cup that fills up with a rippling drink, bubbles rising, in THE MINUM'S
/// black / grey / white. Also usable on its own (see [CupLoader]) as a loading indicator.
class _LoadingScreen extends StatefulWidget {
  final bool done;
  const _LoadingScreen({super.key, required this.done});

  @override
  State<_LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<_LoadingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _fill =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();

  @override
  void dispose() {
    _fill.dispose();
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
            AnimatedBuilder(
              animation: _fill,
              builder: (_, __) {
                // fills to ~90% while loading, and to the brim as soon as the app is ready
                final level = widget.done ? 1.0 : Curves.easeOut.transform(_fill.value) * 0.9;
                return CupLoader(level: level, size: 170);
              },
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

/// A cup that fills with a drink. [level] 0..1 is how full it is; the surface ripples and bubbles
/// rise by themselves. Put it anywhere a spinner would go.
class CupLoader extends StatefulWidget {
  final double level;
  final double size; // cup width
  const CupLoader({super.key, required this.level, this.size = 120});

  @override
  State<CupLoader> createState() => _CupLoaderState();
}

class _CupLoaderState extends State<CupLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _t =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size * 1.55,
      child: AnimatedBuilder(
        animation: _t,
        builder: (_, __) => CustomPaint(painter: _CupPainter(widget.level, _t.value)),
      ),
    );
  }
}

class _CupPainter extends CustomPainter {
  final double level; // 0..1
  final double t; // 0..1 loop
  _CupPainter(this.level, this.t);

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    const ink = Color(0xFF151515);
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.035
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    // cup body: wide at the top, narrower at the bottom
    final top = h * 0.2, bottom = h * 0.96;
    final topL = w * 0.1, topR = w * 0.9, botL = w * 0.22, botR = w * 0.78;
    final body = Path()
      ..moveTo(topL, top)
      ..lineTo(topR, top)
      ..lineTo(botR, bottom)
      ..lineTo(botL, bottom)
      ..close();

    // empty cup
    c.drawPath(body, Paint()..color = Brand.white);

    // drink, clipped to the cup
    c.save();
    c.clipPath(body);
    final cupH = bottom - top;
    final surface = bottom - cupH * level.clamp(0.0, 1.0);
    final amp = w * 0.025 * (level >= 1 ? 0.4 : 1);
    final wave = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += 4) {
      wave.lineTo(x, surface + math.sin((x / w * 2 * math.pi) + t * 2 * math.pi) * amp);
    }
    wave
      ..lineTo(w, h)
      ..close();
    c.drawPath(
        wave,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5A5A5A), Color(0xFF151515)],
          ).createShader(Rect.fromLTWH(0, top, w, cupH)));
    // lighter second wave for depth
    final wave2 = Path()..moveTo(0, h);
    for (double x = 0; x <= w; x += 4) {
      wave2.lineTo(x, surface + 3 + math.sin((x / w * 2 * math.pi) - t * 2 * math.pi + 1.4) * amp);
    }
    wave2
      ..lineTo(w, h)
      ..close();
    c.drawPath(wave2, Paint()..color = const Color(0x33FFFFFF));
    // bubbles rising inside the drink
    for (var i = 0; i < 4; i++) {
      final p = (t + i * 0.25) % 1.0;
      final bx = w * (0.34 + 0.11 * i) + math.sin(p * 6 + i) * 3;
      final by = bottom - (bottom - surface) * p;
      if (by > surface + 4) {
        c.drawCircle(Offset(bx, by), w * (0.016 + 0.006 * (i % 2)), Paint()..color = const Color(0x55FFFFFF));
      }
    }
    c.restore();

    // lid and straw
    c.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(w * 0.05, top - h * 0.07, w * 0.95, top), Radius.circular(w * 0.04)),
        Paint()..color = ink);
    c.drawLine(Offset(w * 0.6, top - h * 0.07), Offset(w * 0.72, h * 0.02), stroke..strokeWidth = w * 0.06);
    stroke.strokeWidth = w * 0.035;
    c.drawPath(body, stroke);
  }

  @override
  bool shouldRepaint(_CupPainter old) => old.level != level || old.t != t;
}
