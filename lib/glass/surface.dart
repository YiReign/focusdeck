import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'runtime.dart';

// The content palette stays independent of the system chrome.
bool darkGlass(BuildContext context) =>
    MediaQuery.platformBrightnessOf(context) == Brightness.dark;

enum GlassRole {
  // Only the bars coexist. Bounds are conservative rectangular areas.
  top(.078),
  tabs(.10),
  sheet(.17),
  menu(.17),
  action(.17);

  const GlassRole(this.budget);
  final double budget;
}

class LiquidGlassSurface extends StatefulWidget {
  const LiquidGlassSurface({
    super.key,
    required this.role,
    required this.radius,
    required this.child,
    this.accent,
    this.iconsOnly = false,
  });
  final GlassRole role;
  final double radius;
  final Color? accent;
  final bool iconsOnly;
  final Widget child;

  @override
  State<LiquidGlassSurface> createState() => _GlassState();
}

class _GlassState extends State<LiquidGlassSurface>
    with TickerProviderStateMixin {
  static const home = Offset(.28, .18);
  late final press = AnimationController.unbounded(vsync: this);
  late final Ticker lightTicker = createTicker(_follow);
  final light = ValueNotifier(home);
  Offset target = home;
  Duration previous = Duration.zero;
  Timer? reset;
  ui.FragmentShader? shader;
  int? pointer;

  void _follow(Duration elapsed) {
    final dt = (elapsed - previous).inMicroseconds / 1e6;
    previous = elapsed;
    light.value = Offset.lerp(light.value, target, 1 - math.exp(-12 * dt))!;
    if ((target - light.value).distance < .001) {
      lightTicker.stop();
      light.value = target;
    }
  }

  void _aim(Offset value) {
    target = value;
    if (!lightTicker.isActive) {
      previous = Duration.zero;
      lightTicker.start();
    }
  }

  void _move(PointerEvent event) {
    if (event.pointer != pointer ||
        MediaQuery.disableAnimationsOf(context) ||
        shader == null) {
      return;
    }
    final size = context.size!;
    _aim(
      Offset(
        (event.localPosition.dx / size.width).clamp(0, 1),
        (event.localPosition.dy / size.height).clamp(0, 1),
      ),
    );
  }

  void _down(PointerDownEvent event) {
    if (pointer != null) return;
    pointer = event.pointer;
    reset?.cancel();
    _move(event);
    springTo(press, 1, pressSpring, MediaQuery.disableAnimationsOf(context));
  }

  void _release(PointerEvent event) {
    if (event.pointer != pointer) return;
    pointer = null;
    springTo(press, 0, pressSpring, MediaQuery.disableAnimationsOf(context));
    if (target != home) {
      reset = Timer(const Duration(milliseconds: 210), () => _aim(home));
    }
  }

  @override
  void dispose() {
    reset?.cancel();
    press.dispose();
    lightTicker.dispose();
    light.dispose();
    shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final dark = darkGlass(context);
    final corners = BorderRadius.circular(widget.radius);
    final runtime = GlassRuntime.instance;
    final route = ModalRoute.of(context);
    final enabled =
        GlassPreferences.enabled(context) && (route?.isCurrent ?? true);
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _release,
      onPointerCancel: _release,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: [
            if (widget.accent != null)
              BoxShadow(
                color: widget.accent!.withValues(alpha: .65),
                blurRadius: 12,
              ),
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .20 : .10),
              offset: const Offset(0, 1),
              blurRadius: 3,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .28 : .14),
              offset: const Offset(0, 12),
              blurRadius: 32,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: corners,
          child: Stack(
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, bounds) {
                    final screen = MediaQuery.sizeOf(context);
                    final size = bounds.biggest;
                    final fits =
                        size.width * size.height <
                        screen.width * screen.height * widget.role.budget;
                    return ListenableBuilder(
                      listenable: Listenable.merge([
                        runtime,
                        press,
                        light,
                        route?.animation,
                        route?.secondaryAnimation,
                      ]),
                      builder: (context, _) {
                        // During route transitions the underlying bars are solid.
                        final stable =
                            (route?.animation?.isCompleted ?? true) &&
                            (route?.secondaryAnimation?.isDismissed ?? true);
                        final tier = enabled && fits && stable
                            ? runtime.value
                            : GlassTier.solid;
                        final tokens = _Tokens(
                          dark,
                          widget.iconsOnly,
                          widget.accent,
                        );
                        final p = press.value.clamp(0.0, 1.0);
                        if (tier == GlassTier.solid) {
                          return DecoratedBox(
                            decoration: BoxDecoration(
                              color: tokens.base,
                              borderRadius: corners,
                              border: Border.all(
                                color: dark
                                    ? const Color(0x24ffffff)
                                    : const Color(0x12000000),
                                width: 0,
                              ),
                            ),
                          );
                        }
                        if (tier == GlassTier.lens) {
                          try {
                            shader ??= runtime.program!.fragmentShader();
                            final config = _Lens(
                              context,
                              shader!,
                              tokens,
                              widget.radius,
                              p,
                              reduced ? home : light.value,
                              MediaQuery.devicePixelRatioOf(context),
                            );
                            return BackdropFilter(
                              filterConfig: config,
                              child: const SizedBox.expand(),
                            );
                          } catch (error) {
                            runtime.shaderFailed(error);
                          }
                        }
                        return BackdropFilter(
                          filter: tokens.frost,
                          child: CustomPaint(
                            painter: _Rim(tokens, widget.radius, p),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              // Only the foreground scales. Never transform the backdrop.
              AnimatedBuilder(
                animation: press,
                builder: (_, child) => Transform.scale(
                  scale: 1 - press.value * (reduced ? .01 : .03),
                  child: child,
                ),
                child: RepaintBoundary(child: widget.child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tokens {
  _Tokens(this.dark, this.iconsOnly, this.accent);
  final bool dark;
  final bool iconsOnly;
  final Color? accent;
  Color get base =>
      accent ?? (dark ? const Color(0xff26262b) : const Color(0xfffcfcfe));
  double get opacity => accent != null
      ? .65
      : dark
      ? (iconsOnly ? .50 : .74)
      : (iconsOnly ? .46 : .72);
  double get saturation => dark ? 1.6 : 1.7;
  double get specular => dark ? .28 : .50;
  static final blur = ui.ImageFilter.blur(sigmaX: 13, sigmaY: 13);
  static final lightFrost = _frost(1.7);
  static final darkFrost = _frost(1.6);
  ui.ImageFilter get frost => dark ? darkFrost : lightFrost;

  static ui.ImageFilter _frost(double s) {
    final r = (1 - s) * .299, g = (1 - s) * .587, b = (1 - s) * .114;
    return ui.ImageFilter.compose(
      inner: blur,
      outer: ColorFilter.matrix([
        r + s,
        g,
        b,
        0,
        0,
        r,
        g + s,
        b,
        0,
        0,
        r,
        g,
        b + s,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ]),
    );
  }
}

/// Resolve after layout, including keyboard, split screen and rotation.
/// Default: physical render target origin. Calibrate origin/units, compose
/// offset and the GLES Y flip on real tablets before claiming parity.
class _Lens implements ImageFilterConfig {
  _Lens(
    this.element,
    this.shader,
    this.tokens,
    this.radius,
    this.press,
    this.light,
    this.dpr,
  );
  final BuildContext element;
  final ui.FragmentShader shader;
  final _Tokens tokens;
  final double radius, press, dpr;
  final Offset light;

  @override
  String get debugShortDescription => 'liquid glass';
  @override
  ui.ImageFilter? get filter => null;

  @override
  ui.ImageFilter resolve(ImageFilterContext context) {
    final box = element.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) * dpr;
    final size = context.bounds.size;
    final r = math.min(radius, size.shortestSide / 2);
    final bezel = math.min((r * .5).clamp(8.0, 20.0), size.shortestSide * .319);
    final color = tokens.base;
    // Exact declaration order in liquid_glass.frag. Slots 0–1 and sampler 0
    // are engine-owned. All lens dimensions are logical pixels.
    final values = <double>[
      origin.dx,
      origin.dy,
      size.width,
      size.height,
      r,
      bezel,
      bezel * .6,
      .04,
      tokens.saturation,
      color.r,
      color.g,
      color.b,
      tokens.opacity,
      light.dx,
      light.dy,
      press,
      tokens.specular,
      dpr,
    ];
    try {
      for (var i = 0; i < values.length; i++) {
        shader.setFloat(i + 2, values[i]);
      }
      return ui.ImageFilter.compose(
        inner: _Tokens.blur,
        outer: ui.ImageFilter.shader(shader),
      );
    } catch (error) {
      GlassRuntime.instance.shaderFailed(error);
      return tokens.frost;
    }
  }
}

class _Rim extends CustomPainter {
  _Rim(this.tokens, this.radius, this.press);
  final _Tokens tokens;
  final double radius, press;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final strength = (tokens.dark ? .45 : 1) * (1 + .25 * press);
    Color white(double a) =>
        Colors.white.withValues(alpha: (a * strength).clamp(0, 1));
    canvas.drawColor(
      tokens.base.withValues(alpha: tokens.opacity),
      BlendMode.srcOver,
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [white(.24), white(0), Colors.black.withValues(alpha: .05)],
          stops: const [0, .62, 1],
        ).createShader(bounds),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, Radius.circular(radius)).deflate(.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [white(.90), white(.16), white(.55)],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(_Rim oldDelegate) =>
      oldDelegate.tokens != tokens ||
      oldDelegate.radius != radius ||
      oldDelegate.press != press;
}
