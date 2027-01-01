import 'package:material_ui/material_ui.dart';

import '../deck.dart';
import '../study.dart';
import '../glass/motion.dart';
import '../glass/overlay.dart';

const weekdays = ['一', '二', '三', '四', '五', '六', '日'];
const gutter = 22.0;

const panelRadius = 18.0;
const dialogShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(20)),
);

const _lightInk = Color(0xFF1A1D21);

class DeckScrollBehavior extends MaterialScrollBehavior {
  const DeckScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

Color foregroundOn(Color color) =>
    color.computeLuminance() > .32 ? _lightInk : Colors.white;

ThemeData focusTheme(
  Color selected, {
  BackgroundColor background = BackgroundColor.lightGray,
  Brightness brightness = Brightness.light,
}) {
  final dark = brightness == Brightness.dark;
  final paper = dark ? const Color(0xFF0F1113) : Color(background.argb);
  final card = dark ? const Color(0xFF1C1F24) : Colors.white;
  final ink = dark ? const Color(0xFFF2F4F7) : _lightInk;
  final muted = dark ? const Color(0xFF9AA3AF) : const Color(0xFF6B7280);
  final quiet = dark ? const Color(0xFF8994A3) : const Color(0xFF808895);
  final line = dark ? const Color(0xFF2A2E35) : const Color(0xFFE5E7EB);
  final track = dark ? const Color(0xFF363C45) : line;
  final dialog = dark ? card : paper;
  // Keep the chosen hue and saturation, lifting lightness for dark surfaces.
  final accent = dark
      ? HSLColor.fromColor(selected).withLightness(.70).toColor()
      : selected;
  final tint = Color.alphaBlend(
    accent.withValues(alpha: dark ? .14 : .10),
    card,
  );
  final foreground = dark ? _lightInk : foregroundOn(accent);
  return ThemeData(
    useMaterial3: true,
    splashFactory: NoSplash.splashFactory,
    scaffoldBackgroundColor: paper,
    primaryColorLight: tint,
    primaryColorDark: Color.lerp(accent, _lightInk, .16),
    secondaryHeaderColor: tint,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: foreground,
      primaryContainer: tint,
      onPrimaryContainer: accent,
      secondary: accent,
      onSecondary: foreground,
      secondaryContainer: tint,
      onSecondaryContainer: accent,
      surface: card,
      surfaceTint: Colors.transparent,
      surfaceContainerLowest: card,
      surfaceContainerLow: card,
      surfaceContainer: card,
      surfaceContainerHigh: card,
      surfaceContainerHighest: track,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: quiet,
      outlineVariant: line,
      error: accent,
      onError: foreground,
    ),
    dividerColor: line,
    iconTheme: IconThemeData(color: ink),
    dialogTheme: DialogThemeData(
      backgroundColor: dialog,
      surfaceTintColor: Colors.transparent,
      shape: dialogShape,
      elevation: 0,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: dialog,
      surfaceTintColor: Colors.transparent,
      shape: dialogShape,
      elevation: 0,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: accent,
      selectionColor: accent.withValues(alpha: .18),
      selectionHandleColor: accent,
    ),
  );
}

extension DeckTheme on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get paper => Theme.of(this).scaffoldBackgroundColor;
  Color get card => Theme.of(this).colorScheme.surface;
  Color get ink => Theme.of(this).colorScheme.onSurface;
  Color get muted => Theme.of(this).colorScheme.onSurfaceVariant;
  Color get quiet => Theme.of(this).colorScheme.outline;
  Color get line => Theme.of(this).colorScheme.outlineVariant;
  Color get track => Theme.of(this).colorScheme.surfaceContainerHighest;
  BorderSide get panelBorder => BorderSide(
    color: MediaQuery.highContrastOf(this) ? muted : line,
    width: paper == card ? 1 : 0,
  );

  Color get accent => Theme.of(this).colorScheme.primary;
  Color get onAccent => Theme.of(this).colorScheme.onPrimary;
  Color get tint => Theme.of(this).colorScheme.primaryContainer;
  TextStyle type(
    double size, {
    Color? color,
    FontWeight weight = FontWeight.w500,
    double spacing = 0,
    double height = 1.32,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color ?? ink,
    letterSpacing: spacing,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get titleStyle =>
      type(34, weight: FontWeight.w800, spacing: -1, height: 1.18);
  TextStyle get sectionStyle =>
      type(20, weight: FontWeight.w700, spacing: -0.4);
  TextStyle get bodyStyle => type(16, height: 1.5);
  TextStyle get captionStyle => type(13, color: muted, height: 1.45);
  TextStyle get labelStyle => type(12, color: muted, weight: FontWeight.w600);
  TextStyle get linkStyle => type(14, color: accent, weight: FontWeight.w600);
}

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
  String minutesLabel(int minutes) => tr('$minutes min', '$minutes 分钟');
  String focusLabel(int ms) {
    if (ms > 0 && ms < 60000) return '${(ms / 1000).ceil()} ${tr("sec", "秒")}';
    return minutesLabel(ms ~/ 60000);
  }
}

String clockDigits(int ms) {
  final seconds = (ms / 1000).ceil();
  return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
}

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
            child: Text(
              title,
              style: large ? context.titleStyle : context.sectionStyle,
            ),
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
    this.scale = 0.97,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final bool? selected;
  final double scale;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final press = AnimationController.unbounded(vsync: this);

  void _press(bool value) {
    springTo(
      press,
      value ? 1 : 0,
      pressSpring,
      MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void dispose() {
    press.dispose();
    super.dispose();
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
          child: AnimatedBuilder(
            animation: press,
            builder: (context, child) => Transform.scale(
              scale:
                  1 -
                  (MediaQuery.disableAnimationsOf(context)
                          ? .01
                          : 1 - widget.scale) *
                      press.value,
              child: Opacity(
                opacity: enabled ? 1 - .18 * press.value.clamp(0, 1) : .45,
                child: child,
              ),
            ),
            child: widget.child,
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
    this.trailingText,
    this.secondary = false,
    this.compact = false,
  });

  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final String? trailingText;
  final bool secondary;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = secondary ? context.accent : context.onAccent;
    final label = Text(
      text,
      textAlign: TextAlign.center,
      style: context.type(
        compact ? 15 : 17,
        weight: trailingText == null ? FontWeight.w700 : FontWeight.w600,
        color: color,
      ),
    );
    return Press(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 44 : 56),
        decoration: BoxDecoration(
          color: secondary ? context.tint : context.accent,
          borderRadius: BorderRadius.circular(compact ? 14 : 16),
        ),
        padding: trailingText == null
            ? EdgeInsets.symmetric(horizontal: compact ? 10 : 20, vertical: 9)
            : EdgeInsets.zero,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            if (icon != null) ...[
              Icon(icon, color: color, size: compact ? 20 : 23),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: trailingText == null
                  ? label
                  : FittedBox(fit: BoxFit.scaleDown, child: label),
            ),
            if (trailingText != null) ...[
              const SizedBox(width: 10),
              Text(trailingText!, style: context.type(13, color: color)),
              Icon(Icons.arrow_forward_rounded, size: 20, color: color),
            ],
          ],
        ),
      ),
    );
  }
}

class PlainAction extends StatelessWidget {
  const PlainAction(
    this.text, {
    super.key,
    required this.onTap,
    this.icon,
    this.color,
  });
  final Color? color;

  final String text;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = context.linkStyle.copyWith(color: color);
    return Press(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, color: style.color, size: 18),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(text, style: style, textAlign: TextAlign.center),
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
        decoration: BoxDecoration(color: context.paper, shape: BoxShape.circle),
        child: Icon(icon, color: context.accent, size: 22),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: context.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(panelRadius),
      side: context.panelBorder,
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

class ValueRow extends StatelessWidget {
  const ValueRow({
    super.key,
    this.icon,
    required this.title,
    required this.value,
    required this.onTap,
    this.titleStyle,
    this.valueStyle,
    this.minHeight = 56,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final IconData? icon;
  final String title;
  final String value;
  final VoidCallback onTap;
  final TextStyle? titleStyle;
  final TextStyle? valueStyle;
  final double minHeight;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final hasIcon = icon != null;
    final valueText = Text(
      value,
      style: valueStyle ?? context.captionStyle,
      textAlign: TextAlign.end,
    );
    return Press(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: padding,
        child: Row(
          children: [
            if (hasIcon) ...[
              Icon(icon, size: 20, color: context.muted),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Text(title, style: titleStyle ?? context.bodyStyle),
            ),
            if (value.isNotEmpty) ...[
              SizedBox(width: hasIcon ? 8 : 6),
              if (hasIcon) Expanded(child: valueText) else valueText,
            ],
            if (hasIcon) const SizedBox(width: 5),
            Icon(
              Icons.chevron_right_rounded,
              size: hasIcon ? 19 : 18,
              color: context.quiet,
            ),
          ],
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
      Divider(color: context.line, thickness: 0, height: 1, indent: indent);
}

InputDecoration fieldDecoration(
  BuildContext context,
  String hint, {
  String? suffix,
  String? error,
}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: context.type(15, color: context.quiet),
    errorText: error,
    errorMaxLines: 4,
    suffixText: suffix,
    filled: true,
    fillColor: context.card,
    contentPadding: const EdgeInsets.all(16),
    enabledBorder: border(context.line),
    focusedBorder: border(context.accent),
    errorBorder: border(context.accent),
    focusedErrorBorder: border(context.accent),
  );
}

Future<T?> showPanel<T>(BuildContext context, String title, Widget body) {
  return Navigator.push(
    context,
    GlassOverlay<T>(
      context,
      Builder(
        builder: (context) => Material(
          color: Theme.of(context).dialogTheme.backgroundColor,
          shape: dialogShape,
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Heading(
                  title,
                  trailing: RoundIcon(
                    Icons.close_rounded,
                    context.tr('Close', '关闭'),
                    onTap: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(height: 16),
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
  String action, {
  String? cancel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(title, style: context.sectionStyle),
      content: Text(message, style: context.bodyStyle),
      actionsOverflowButtonSpacing: 8,
      actions: [
        PlainAction(
          cancel ?? context.tr('Cancel', '取消'),
          onTap: () => Navigator.pop(context, false),
        ),
        ActionButton(
          action,
          compact: true,
          onTap: () => Navigator.pop(context, true),
        ),
      ],
    ),
  );
  return result ?? false;
}

const cornerButtonSize = 44.0;
const pageTitleInsets = EdgeInsets.only(right: cornerButtonSize + 12);

EdgeInsets contentInsets(BuildContext context, {required bool flow}) {
  final safe = MediaQuery.paddingOf(context);
  return EdgeInsets.fromLTRB(
    gutter,
    safe.top + 16,
    gutter,
    safe.bottom + (flow ? 24 : 110),
  );
}
