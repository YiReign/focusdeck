import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'runtime.dart';

// The content palette stays independent of the system chrome.
bool darkGlass(BuildContext context) =>
    MediaQuery.platformBrightnessOf(context) == Brightness.dark;

enum GlassRole { top, tabs, sheet, menu }

class LiquidGlassSurface extends StatefulWidget {
  const LiquidGlassSurface({
    super.key,
    required this.role,
    required this.radius,
    required this.child,
  });
  final GlassRole role;
  final double radius;
  final Widget child;

  @override
  State<LiquidGlassSurface> createState() => _GlassState();
}

class _GlassState extends State<LiquidGlassSurface>
    with SingleTickerProviderStateMixin {
  late final press = AnimationController.unbounded(vsync: this);
  ui.FragmentShader? shader;
  int? pointer;

  void _down(PointerDownEvent event) {
    if (pointer != null) return;
    pointer = event.pointer;
    springTo(press, 1, pressSpring, MediaQuery.disableAnimationsOf(context));
  }

  void _release(PointerEvent event) {
    if (event.pointer != pointer) return;
    pointer = null;
    springTo(press, 0, pressSpring, MediaQuery.disableAnimationsOf(context));
  }

  @override
  void dispose() {
    press.dispose();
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
      onPointerUp: _release,
      onPointerCancel: _release,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: [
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
                child: ListenableBuilder(
                  listenable: Listenable.merge([runtime, press]),
                  builder: (context, _) {
                    // Only the front route samples the backdrop.
                    final tier = enabled ? runtime.value : GlassTier.solid;
                    final tokens = _Tokens(dark, widget.role);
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
                ),
              ),
              // Only the foreground scales. Never transform the backdrop.
              AnimatedBuilder(
                animation: press,
                builder: (_, child) => Transform.scale(
                  scale: 1 - press.value * (reduced ? .01 : .02),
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
  _Tokens(this.dark, this.role);
  final bool dark;
  final GlassRole role;
  Color get base => dark ? const Color(0xff202629) : const Color(0xfffcfcfe);
  double get opacity => switch (role) {
    GlassRole.tabs => dark ? .72 : .56,
    GlassRole.top => dark ? .74 : .64,
    GlassRole.menu => dark ? .76 : .72,
    GlassRole.sheet => dark ? .50 : .46,
  };
  double get saturation => dark ? 1.6 : 1.7;
  double get specular => dark ? .28 : .50;
  // Keep the prefilter narrower than the lens displacement. At sigma 13
  // even a full-width edge shift sampled nearly the same color.
  static final blur = ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4);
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
/// Impeller supplies texture coordinates in physical pixels.
class _Lens implements ImageFilterConfig {
  _Lens(
    this.element,
    this.shader,
    this.tokens,
    this.radius,
    this.press,
    this.dpr,
  );
  final BuildContext element;
  final ui.FragmentShader shader;
  final _Tokens tokens;
  final double radius, press, dpr;
  static const home = Offset(.28, .18);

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
    final bezel = math.min((r * .6).clamp(8.0, 20.0), size.shortestSide * .319);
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
      math.min(11.0, bezel * .60),
      .04,
      tokens.saturation,
      color.r,
      color.g,
      color.b,
      tokens.opacity,
      home.dx,
      home.dy,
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
        outer: ui.ImageFilter.shader(shader, filterQuality: FilterQuality.low),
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
    final strength = (tokens.dark ? .45 : 1) * (1 + .08 * press);
    Color white(double a) =>
        Colors.white.withValues(alpha: (a * strength).clamp(0, 1));
    canvas.drawRect(
      bounds,
      Paint()..color = tokens.base.withValues(alpha: tokens.opacity),
    );
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            white(.36),
            white(0),
            Colors.black.withValues(alpha: .02),
            Colors.black.withValues(alpha: .15),
          ],
          stops: const [0, .45, .83, 1],
        ).createShader(bounds),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, Radius.circular(radius)).deflate(.8),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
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
