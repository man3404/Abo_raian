import 'dart:math' as math;

import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
//  شعار MASCAN
//  منزلان متشابكان يشكّلان حرف M، وبينهما باب ذهبي.
//  الرسم على لوحة 100×100، مطابق لملف branding/mascan_logo.svg
// ─────────────────────────────────────────────

const Color _navy = Color(0xFF1A2744);
const Color _gold = Color(0xFFD4AF37);

class MascanLogo extends StatelessWidget {
  final double size;

  /// true: داخل المربع النيلي، false: الرمز وحده بخلفية شفافة
  final bool tile;

  /// مقدار اكتمال الرسم من 0 إلى 1
  final double progress;

  const MascanLogo({
    super.key,
    this.size = 48,
    this.tile = true,
    this.progress = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'MASCAN',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _MascanLogoPainter(progress: progress, tile: tile),
      ),
    );
  }
}

class _MascanLogoPainter extends CustomPainter {
  final double progress;
  final bool tile;

  const _MascanLogoPainter({required this.progress, required this.tile});

  static double _phase(double t, double begin, double end) =>
      ((t - begin) / (end - begin)).clamp(0.0, 1.0).toDouble();

  static void _drawPartial(Canvas canvas, Path path, Paint paint, double t) {
    if (t <= 0) return;
    if (t >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);

    if (tile) {
      const rect = Rect.fromLTWH(0, 0, 100, 100);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(23)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2C4272), _navy, Color(0xFF0D1626)],
            stops: [0, 0.55, 1],
          ).createShader(rect),
      );
    }

    final goldShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF0D690), _gold, Color(0xFFB8891F)],
    ).createShader(const Rect.fromLTRB(40, 30, 82, 78));

    Paint stroke() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.5
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;

    // المنزل الذهبي (خلف الأبيض) يُرسم من القاعدة إلى الأعلى
    final goldHouse = Path()
      ..moveTo(78, 78)
      ..lineTo(78, 52)
      ..lineTo(61, 35)
      ..lineTo(44, 52);
    _drawPartial(canvas, goldHouse, stroke()..shader = goldShader,
        Curves.easeInOut.transform(_phase(progress, 0.25, 0.8)));

    // المنزل الأبيض
    final whiteHouse = Path()
      ..moveTo(22, 78)
      ..lineTo(22, 40)
      ..lineTo(39, 23)
      ..lineTo(59, 43);
    _drawPartial(canvas, whiteHouse, stroke()..color = Colors.white,
        Curves.easeInOut.transform(_phase(progress, 0, 0.6)));

    // الباب ينمو من الأرض
    final door = Curves.easeOutBack.transform(_phase(progress, 0.7, 1));
    if (door > 0) {
      canvas.save();
      canvas.translate(50, 78);
      canvas.scale(1, door);
      canvas.translate(-50, -78);
      canvas.drawRRect(
        RRect.fromLTRBAndCorners(
          43,
          58,
          57,
          78,
          topLeft: const Radius.circular(7),
          topRight: const Radius.circular(7),
        ),
        Paint()..shader = goldShader,
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MascanLogoPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.tile != tile;
}

/// الشعار وهو يرسم نفسه مرة واحدة عند الظهور.
class AnimatedMascanLogo extends StatelessWidget {
  final double size;
  final bool tile;

  const AnimatedMascanLogo({super.key, this.size = 96, this.tile = true});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return MascanLogo(size: size, tile: tile);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1600),
      builder: (context, value, _) =>
          MascanLogo(size: size, tile: tile, progress: value),
    );
  }
}

/// شاشة التحميل. تعرض الشعار أثناء انتظار الدخول ولا تضيف أي تأخير.
class MascanSplash extends StatefulWidget {
  const MascanSplash({super.key});

  @override
  State<MascanSplash> createState() => _MascanSplashState();
}

class _MascanSplashState extends State<MascanSplash>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 1600);

  // مراحل التحقق تستبدل هذه الشاشة بنسخة جديدة منها،
  // فنكمل الحركة من حيث وصلت بدل إعادتها من البداية
  static int _alive = 0;
  static DateTime? _startedAt;
  static DateTime? _leftAt;

  late final AnimationController _controller =
      AnimationController(vsync: this, duration: _duration);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final left = _leftAt;
    final isNewRun = _alive == 0 &&
        (left == null || now.difference(left) > const Duration(seconds: 1));
    if (isNewRun || _startedAt == null) _startedAt = now;
    _alive++;

    final elapsed = now.difference(_startedAt!).inMilliseconds;
    _controller.forward(
      from: math.min(1.0, elapsed / _duration.inMilliseconds),
    );
  }

  @override
  void dispose() {
    _alive--;
    _leftAt = DateTime.now();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    return Scaffold(
      backgroundColor: _navy,
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = reduceMotion ? 1.0 : _controller.value;
            final name = Curves.easeOut
                .transform(((t - 0.6) / 0.4).clamp(0.0, 1.0).toDouble());
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MascanLogo(size: 132, tile: false, progress: t),
                Opacity(
                  opacity: name,
                  child: const Text(
                    'MASCAN',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      color: _gold,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 8,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                const SizedBox(
                  width: 120,
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: _gold,
                    backgroundColor: Color(0x33FFFFFF),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
