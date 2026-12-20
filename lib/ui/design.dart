import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart';

import '../study.dart';

const paper = Color(0xFFF3F6F4);
const ink = Color(0xFF142B29);
const muted = Color(0xFF586D69);
const quiet = Color(0xFF6B7F7B);
const pine = Color(0xFF006F61);
const tint = Color(0xFFDDF1EB);
const line = Color(0x19132F2A);
const track = Color(0xFFE2EAE7);
const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
const gutter = 22.0;

extension Copy on BuildContext {
  String tr(String en, String zh) =>
      Localizations.localeOf(this).languageCode == 'zh' ? zh : en;
  String shortDate(DateTime d) =>
      tr('${d.month}/${d.day}', '${d.month}月${d.day}日');
  String weekDay(DateTime d) => tr(
    const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][d.weekday - 1],
    '周${weekdays[d.weekday - 1]}',
  );
  String longDate(DateTime d) => tr(dayKey(d), '${d.year}年${shortDate(d)}');
  String focusLabel(int ms) {
    if (ms > 0 && ms < 60000) return '${(ms / 1000).ceil()} ${tr("sec", "秒")}';
    return '${ms ~/ 60000} ${tr("min", "分钟")}';
  }
}

String clockDigits(int ms) {
  final seconds = (ms / 1000).ceil();
  return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
}

TextStyle type(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w500,
  double spacing = 0,
  double height = 1.32,
}) => TextStyle(
  fontSize: size,
  fontWeight: weight,
  height: height,
  color: color,
  letterSpacing: spacing,
  fontFeatures: const [FontFeature.tabularFigures()],
);

TextStyle get titleStyle =>
    type(34, weight: FontWeight.w800, spacing: -1, height: 1.18);
TextStyle get sectionStyle => type(20, weight: FontWeight.w700, spacing: -0.4);
TextStyle get bodyStyle => type(16, height: 1.5);
TextStyle get captionStyle => type(13, color: muted, height: 1.45);
TextStyle get linkStyle => type(14, color: pine, weight: FontWeight.w600);

class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.trailing, this.large = false});

  final String title;
  final Widget? trailing;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(title, style: large ? titleStyle : sectionStyle),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.child,
    required this.onTap,
    this.label,
    this.selected,
    this.scale = 0.965,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;
  final double scale;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;

  void _press(bool value) {
    if (_down != value) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.label,
      child: Listener(
        onPointerDown: enabled ? (_) => _press(true) : null,
        onPointerUp: (_) => _press(false),
        onPointerCancel: (_) => _press(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapCancel: enabled ? () => _press(false) : null,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 130),
            curve: Curves.easeOutCubic,
            scale: _down ? widget.scale : 1,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 130),
              opacity: !enabled ? 0.45 : (_down ? 0.72 : 1),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

class ActionButton extends StatelessWidget {
  const ActionButton(
    this.text, {
    super.key,
    required this.onTap,
    this.icon,
    this.secondary = false,
    this.compact = false,
  });

  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool secondary;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = secondary ? pine : Colors.white;
    return Press(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 44 : 56),
        decoration: BoxDecoration(
          color: secondary ? tint : pine,
          borderRadius: BorderRadius.circular(40),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 16 : 20,
          vertical: 9,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            if (icon != null) ...[
              Icon(icon, color: color, size: compact ? 20 : 23),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: type(
                  compact ? 15 : 17,
                  weight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PlainAction extends StatelessWidget {
  const PlainAction(this.text, {super.key, required this.onTap, this.icon});

  final String text;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Press(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: pine, size: 18),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(text, style: linkStyle, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

class RoundIcon extends StatelessWidget {
  const RoundIcon(this.icon, this.label, {super.key, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Press(
      label: label,
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.78),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white),
        ),
        child: Icon(icon, color: ink, size: 22),
      ),
    );
  }
}

// One clipped filter per glass surface. Ordinary list rows never use a filter.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 28,
    this.accent = false,
    this.floating = false,
  });

  final Widget child;
  final double radius;
  final bool accent;
  final bool floating;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: [
          BoxShadow(
            color: ink.withValues(alpha: floating ? 0.13 : 0.07),
            blurRadius: floating ? 26 : 18,
            offset: const Offset(0, 8),
            spreadRadius: -5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: corners,
              border: Border.all(color: Colors.white.withValues(alpha: 0.96)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.92),
                  (accent ? const Color(0xFFD6EEE7) : Colors.white).withValues(
                    alpha: floating ? 0.68 : 0.85,
                  ),
                ],
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: corners,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66FFFFFF), Color(0x00FFFFFF)],
                  stops: [0, 0.17],
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class Rule extends StatelessWidget {
  const Rule({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) =>
      Divider(color: line, thickness: 1, height: 1, indent: indent);
}

InputDecoration fieldDecoration(String hint, {String? suffix, String? error}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: type(15, color: quiet),
    errorText: error,
    suffixText: suffix,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.all(16),
    enabledBorder: border(line),
    focusedBorder: border(pine),
    errorBorder: border(pine),
    focusedErrorBorder: border(pine),
  );
}

Future<T?> showPanel<T>(BuildContext context, String title, Widget body) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: paper,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
    ),
    builder: (context) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          gutter,
          10,
          gutter,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    height: 4,
                    width: 34,
                    decoration: BoxDecoration(
                      color: line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Heading(
                  title,
                  trailing: RoundIcon(
                    Icons.close_rounded,
                    context.tr('Close', '关闭'),
                    onTap: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(height: 20),
                body,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message,
  String action,
) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: paper,
      surfaceTintColor: Colors.transparent,
      title: Text(title, style: sectionStyle),
      content: Text(message, style: bodyStyle),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('Cancel', '取消')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

const barHeight = 54.0;

EdgeInsets contentInsets(BuildContext context, {required bool flow}) {
  final safe = MediaQuery.paddingOf(context);
  return EdgeInsets.fromLTRB(
    gutter,
    safe.top + barHeight + 16,
    gutter,
    safe.bottom + (flow ? 24 : 110),
  );
}
