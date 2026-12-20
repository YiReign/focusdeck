import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

const pressSpring = SpringDescription(mass: 1, stiffness: 520, damping: 36);
const selectionSpring = SpringDescription(mass: 1, stiffness: 420, damping: 34);
const sheetSpring = SpringDescription(mass: 1, stiffness: 260, damping: 28);
final menuSpring = SpringDescription.withDampingRatio(mass: 1, stiffness: 300);

void springTo(
  AnimationController controller,
  double target,
  SpringDescription spring,
  bool reduced,
) {
  if (reduced) {
    controller.value = target;
    return;
  }
  controller.animateWith(
    SpringSimulation(
      spring,
      controller.value,
      target,
      controller.velocity,
      snapToEnd: true,
    ),
  );
}

/// A single sliding fill shared by all segments.
class SelectionPill extends StatefulWidget {
  const SelectionPill({
    super.key,
    required this.index,
    required this.count,
    required this.child,
  });
  final int index;
  final int count;
  final Widget child;

  @override
  State<SelectionPill> createState() => _SelectionPillState();
}

class _SelectionPillState extends State<SelectionPill>
    with SingleTickerProviderStateMixin {
  late final position = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );
  @override
  void didUpdateWidget(SelectionPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      springTo(
        position,
        widget.index.toDouble(),
        selectionSpring,
        MediaQuery.disableAnimationsOf(context),
      );
    }
  }

  @override
  void dispose() {
    position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: position,
    builder: (context, child) => Align(
      alignment: Alignment(-1 + 2 * position.value / (widget.count - 1), 0),
      child: FractionallySizedBox(
        widthFactor: 1 / widget.count,
        heightFactor: 1,
        child: Transform.scale(
          scaleX: 1 + (position.velocity.abs() * .003).clamp(0, .035),
          child: child,
        ),
      ),
    ),
    child: widget.child,
  );
}
