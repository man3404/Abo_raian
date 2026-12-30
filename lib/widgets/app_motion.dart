import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

// ─────────────────────────────────────────────
//  المؤثرات الحركية المشتركة للتطبيق
//  كلها تحترم إعداد "تقليل الحركة" في نظام الجهاز
// ─────────────────────────────────────────────

bool _reduceMotion(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// انتقال موحّد بين الصفحات: تلاشٍ مع انزلاق خفيف يراعي اتجاه اللغة.
/// يُطبَّق من ThemeData على كل MaterialPageRoute في التطبيق.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (_reduceMotion(context)) return child;

    final startX = Directionality.of(context) == TextDirection.rtl ? -1 : 1;

    return FadeTransition(
      opacity: animation.drive(
        CurveTween(curve: const Interval(0, 0.7, curve: Curves.easeOut)),
      ),
      child: SlideTransition(
        position: animation.drive(
          Tween<Offset>(
            begin: Offset(0.08 * startX, 0),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeOutCubic)),
        ),
        child: child,
      ),
    );
  }
}

/// ظهور تدريجي من الأسفل، متتابع حسب [index].
///
/// عند تمرير [id] تعمل الحركة مرة واحدة فقط لكل عنصر في الصفحة، فلا تتكرر
/// عند التمرير أو البحث أو تحديث البيانات.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Object? id;
  final int index;
  final Duration delay;
  final double distance;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.id,
    this.index = 0,
    this.delay = Duration.zero,
    this.distance = 22,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  // العناصر التي ظهرت سابقاً في كل صفحة
  static final Expando<Set<Object>> _shown = Expando<Set<Object>>();

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (_reduceMotion(context) || _alreadyShown()) {
      _controller.value = 1;
      return;
    }

    final wait = widget.delay +
        Duration(milliseconds: 55 * math.min(math.max(widget.index, 0), 8));
    if (wait == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(wait, () {
        if (mounted) _controller.forward();
      });
    }
  }

  bool _alreadyShown() {
    final id = widget.id;
    final route = ModalRoute.of(context);
    if (id == null || route == null) return false;
    final shown = _shown[route] ??= <Object>{};
    return !shown.add(id);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, widget.distance * (1 - _curve.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// انكماش خفيف عند اللمس. لا يستهلك اللمسة، فيعمل حول InkWell وGestureDetector.
class PressScale extends StatefulWidget {
  final Widget child;
  final double scale;

  const PressScale({super.key, required this.child, this.scale = 0.97});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;
  Offset _origin = Offset.zero;

  void _set(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (event) {
        _origin = event.position;
        _set(true);
      },
      // التمرير ليس ضغطاً
      onPointerMove: (event) {
        if (_pressed && (event.position - _origin).distance > 10) _set(false);
      },
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed && !_reduceMotion(context) ? widget.scale : 1,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// عدّ تصاعدي للأرقام. يقبل نصاً يبدأ برقم مثل "12" أو "4500 ر.س"،
/// ويعرض أي نص آخر كما هو.
class CountUpText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;

  const CountUpText(this.text, {super.key, this.style, this.maxLines});

  static final RegExp _pattern = RegExp(r'^([0-9]{1,15})(.*)$', dotAll: true);

  @override
  Widget build(BuildContext context) {
    final match = _pattern.firstMatch(text);
    if (match == null || _reduceMotion(context)) {
      return Text(text, style: style, maxLines: maxLines);
    }

    final target = double.parse(match.group(1)!);
    final suffix = match.group(2)!;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: target),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Text(
        '${value.round()}$suffix',
        style: style,
        maxLines: maxLines,
      ),
    );
  }
}

/// قفزة خفيفة للأيقونة المختارة في شريط التنقل.
class PopIn extends StatelessWidget {
  final Widget child;

  const PopIn({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    if (_reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.elasticOut,
      builder: (context, value, child) =>
          Transform.scale(scale: value, child: child),
      child: child,
    );
  }
}

/// لمعة ذهبية تمر فوق الزر كل بضع ثوانٍ.
class Sheen extends StatefulWidget {
  final Widget child;
  final BorderRadius borderRadius;

  const Sheen({super.key, required this.child, required this.borderRadius});

  @override
  State<Sheen> createState() => _SheenState();
}

class _SheenState extends State<Sheen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (!_reduceMotion(context))
          Positioned.fill(
            child: IgnorePointer(
              child: ClipRRect(
                borderRadius: widget.borderRadius,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    // اللمعة في أول 40% من الدورة ثم سكون
                    final t = math.min(_controller.value / 0.4, 1.0);
                    return FractionalTranslation(
                      translation: Offset(1.2 - 2.4 * t, 0),
                      child: child,
                    );
                  },
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-1, -0.4),
                        end: Alignment(1, 0.4),
                        colors: [
                          Color(0x00E9CE8A),
                          Color(0x59E9CE8A),
                          Color(0x00E9CE8A),
                        ],
                        stops: [0.35, 0.5, 0.65],
                      ),
                    ),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// حلقات نابضة حول عنصر (شاشة البصمة وشاشة انتظار الموافقة).
class PulseRings extends StatefulWidget {
  final Widget child;
  final Color color;
  final double size;

  const PulseRings({
    super.key,
    required this.child,
    this.color = const Color(0xFFD4AF37),
    this.size = 210,
  });

  @override
  State<PulseRings> createState() => _PulseRingsState();
}

class _PulseRingsState extends State<PulseRings>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reduceMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PulseRingsPainter(_controller, widget.color),
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}

class _PulseRingsPainter extends CustomPainter {
  final Animation<double> animation;
  final Color color;

  _PulseRingsPainter(this.animation, this.color) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2;

    for (var i = 0; i < 2; i++) {
      final t = (animation.value + i / 2) % 1.0;
      final alpha = (110 * (1 - t)).round();
      canvas.drawCircle(
        center,
        maxRadius * (0.5 + 0.5 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color.withAlpha(alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PulseRingsPainter oldDelegate) =>
      oldDelegate.color != color;
}
