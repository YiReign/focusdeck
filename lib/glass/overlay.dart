import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'surface.dart';

/// A single-detent sheet or a trailing menu. The large editor stays opaque.
class GlassOverlay<T> extends PopupRoute<T> {
  GlassOverlay(BuildContext context, this.content, {this.menu = false})
    : reduced = MediaQuery.disableAnimationsOf(context),
      barrierLabel = MaterialLocalizations.of(context).modalBarrierDismissLabel;

  final Widget content;
  final bool reduced, menu;
  @override
  final String barrierLabel;
  @override
  bool get barrierDismissible => true;
  @override
  Color get barrierColor =>
      menu ? const Color(0x14000000) : const Color(0x42000000);
  @override
  Duration get transitionDuration =>
      Duration(milliseconds: reduced ? 120 : 450);

  final _sheet = GlobalKey();
  double get _travel => (_sheet.currentContext?.size?.height ?? 1) + 48;
  double? _releaseVelocity;

  void _settle(double velocity) {
    controller!.animateWith(
      SpringSimulation(
        sheetSpring,
        controller!.value,
        1,
        velocity,
        snapToEnd: true,
      ),
    );
  }

  @override
  Simulation? createSimulation({required bool forward}) {
    if (reduced) return null;
    return SpringSimulation(
      menu ? menuSpring : sheetSpring,
      controller!.value,
      forward ? 1 : 0,
      _releaseVelocity ?? controller!.velocity,
      tolerance: const Tolerance(distance: .005, velocity: .15),
      snapToEnd: true,
    );
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 6, 12, keyboard + 10),
        child: LayoutBuilder(
          builder: (context, bounds) {
            final width = math.min(menu ? 188.0 : 560.0, bounds.maxWidth);

            final child = Material(
              type: MaterialType.transparency,
              child: SizedBox(
                key: _sheet,
                width: width,
                child: menu
                    ? content
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onVerticalDragUpdate: reduced
                                ? null
                                : (details) {
                                    controller!.value =
                                        (controller!.value -
                                                details.delta.dy / _travel)
                                            .clamp(.01, 1);
                                  },
                            onVerticalDragCancel: reduced
                                ? null
                                : () => _settle(0),
                            onVerticalDragEnd: reduced
                                ? null
                                : (details) {
                                    final velocity =
                                        -(details.primaryVelocity ?? 0) /
                                        _travel;
                                    if (controller!.value + velocity * .22 <
                                        .72) {
                                      _releaseVelocity = velocity;
                                      Navigator.pop(context);
                                    } else {
                                      _settle(velocity);
                                    }
                                  },
                            child: LiquidGlassSurface(
                              role: GlassRole.sheet,
                              radius: 28,
                              child: SizedBox(
                                width: 112,
                                height: 44,
                                child: Center(
                                  child: Container(
                                    width: 36,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface
                                          .withValues(alpha: .60),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Flexible(child: content),
                        ],
                      ),
              ),
            );
            return AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, child) {
                final t = animation.value;
                return CustomSingleChildLayout(
                  delegate: _Placement(t, reduced, menu),
                  child: reduced ? Opacity(opacity: t, child: child) : child,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _Placement extends SingleChildLayoutDelegate {
  const _Placement(this.t, this.reduced, this.menu);
  final double t;
  final bool reduced, menu;
  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();
  @override
  Offset getPositionForChild(Size size, Size childSize) {
    if (menu) {
      return Offset(
        (size.width - childSize.width) / 2 +
            math.min(290, size.width / 2) -
            childSize.width / 2,
        math.min(size.height - childSize.height, 54 - (1 - t) * 10),
      );
    }
    return Offset(
      (size.width - childSize.width) / 2,
      size.height -
          childSize.height +
          (1 - t) * (reduced ? 8 : childSize.height + 48),
    );
  }

  @override
  bool shouldRelayout(_Placement oldDelegate) =>
      oldDelegate.t != t || oldDelegate.reduced != reduced;
}
