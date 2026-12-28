import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';

void tapFeedback() => HapticFeedback.selectionClick().ignore();

const _cut = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(AppTheme.corner)),
);

/// The one main action on a screen: a solid block of ink.
class SolidButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// Block and lettering; the page's ink and paper unless given.
  final Color? fill;
  final Color? on;
  final double height;

  const SolidButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.fill,
    this.on,
    this.height = 56,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = fill ?? scheme.primary;
    final fg = on ?? scheme.onPrimary;
    return FilledButton(
      onPressed: onPressed,
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        minimumSize: WidgetStatePropertyAll(Size(64, height)),
        shape: const WidgetStatePropertyAll(_cut),
        backgroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return bg.withValues(alpha: 0.3);
          if (s.contains(WidgetState.pressed)) return Color.lerp(bg, fg, 0.18);
          return bg;
        }),
        foregroundColor: WidgetStatePropertyAll(fg),
        overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.08)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18),
        ),
        textStyle: WidgetStatePropertyAll(
          Theme.of(context).textTheme.labelLarge?.copyWith(
            fontFamily: 'Saira',
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      child: _label(label, icon),
    );
  }
}

/// A second choice next to a [SolidButton]: the same block, only outlined.
class LineButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? ink;
  final double height;

  const LineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.ink,
    this.height = 56,
  });

  @override
  Widget build(BuildContext context) {
    final c = ink ?? AppTheme.inkOf(context);
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: c,
        minimumSize: Size(64, height),
        side: BorderSide(color: c, width: 1.5),
        shape: _cut,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontFamily: 'Saira',
        ),
      ),
      child: _label(label, icon),
    );
  }
}

Widget _label(String label, IconData? icon) {
  final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
  if (icon == null) return text;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 21),
      const SizedBox(width: 9),
      Flexible(child: text),
    ],
  );
}

/// A square key with one icon, for the corners of the map.
class SquareKey extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final Color fill;
  final Color ink;

  const SquareKey({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.fill,
    required this.ink,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: () {
      tapFeedback();
      onPressed();
    },
    icon: Icon(icon, size: 22),
    style: IconButton.styleFrom(
      foregroundColor: ink,
      backgroundColor: fill,
      fixedSize: const Size.square(48),
      shape: _cut,
    ),
  );
}

/// Words to choose between; the chosen one is underlined with a thick stroke.
class InkTabs<T> extends StatelessWidget {
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  final Color? ink;

  /// Share the full width instead of sitting together at the left.
  final bool spread;

  const InkTabs({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.ink,
    this.spread = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = ink ?? AppTheme.inkOf(context);
    final style = Theme.of(context).textTheme.titleMedium;
    Widget tab(T key, String label) {
      final on = key == value;
      return Semantics(
        button: true,
        selected: on,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          onTap: () {
            if (on) return;
            tapFeedback();
            onChanged(key);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Align(
              alignment: spread ? Alignment.center : Alignment.centerLeft,
              widthFactor: 1,
              heightFactor: 1,
              child: IntrinsicWidth(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      style: style?.copyWith(
                        color: on ? c : c.withValues(alpha: 0.72),
                      ),
                    ),
                    const SizedBox(height: 4),
                    AnimatedContainer(
                      duration: AppTheme.motion(
                        context,
                        const Duration(milliseconds: 160),
                      ),
                      height: 4,
                      color: on ? c : c.withValues(alpha: 0),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final tabs = [
      for (final e in options.entries)
        spread ? Expanded(child: tab(e.key, e.value)) : tab(e.key, e.value),
    ];
    return Row(
      mainAxisSize: spread ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (final (i, t) in tabs.indexed) ...[
          if (i > 0 && !spread) const SizedBox(width: 20),
          t,
        ],
      ],
    );
  }
}

/// − 4 +
class CountStepper extends StatelessWidget {
  final int count;
  final int min, max;
  final ValueChanged<int> onChanged;
  final Color? ink;

  /// What is being counted, for screen readers: "people".
  final String noun;

  const CountStepper({
    super.key,
    required this.count,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.noun,
    this.ink,
  });

  @override
  Widget build(BuildContext context) {
    final c = ink ?? AppTheme.inkOf(context);
    Widget key(IconData icon, String label, int next) => IconButton(
      tooltip: label,
      onPressed: next < min || next > max
          ? null
          : () {
              tapFeedback();
              onChanged(next);
            },
      style: IconButton.styleFrom(
        foregroundColor: c,
        disabledForegroundColor: c.withValues(alpha: 0.3),
        fixedSize: const Size.square(44),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(AppTheme.corner),
          ),
          side: BorderSide(color: c.withValues(alpha: 0.45), width: 1.5),
        ),
      ),
      icon: Icon(icon, size: 18),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        key(CupertinoIcons.minus, 'Fewer $noun', count - 1),
        SizedBox(
          width: 44,
          child: Text(
            '$count',
            textAlign: TextAlign.center,
            semanticsLabel: '$count $noun',
            style: AppTheme.stencil(24, color: c),
          ),
        ),
        key(CupertinoIcons.plus, 'More $noun', count + 1),
      ],
    );
  }
}

/// A line of a printed form: name on the left, value on the right, rule under.
class LedgerRow extends StatelessWidget {
  final String label;
  final String value;
  final String? note;
  final Color? ink;
  final Color? rule;
  final bool strong;
  final bool last;

  const LedgerRow(
    this.label,
    this.value, {
    super.key,
    this.note,
    this.ink,
    this.rule,
    this.strong = false,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = ink ?? AppTheme.inkOf(context);
    final style = (strong ? text.titleMedium : text.bodyLarge)?.copyWith(
      color: c,
      height: 1.25,
    );
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: last
            ? null
            : BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: rule ?? AppTheme.ruleOf(context)),
                ),
              ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: style),
                  if (note != null)
                    Text(
                      note!,
                      style: text.bodySmall?.copyWith(
                        color: ink == null ? null : c.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              value,
              style: style?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: AppTheme.tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row that goes somewhere or does something.
class ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? note;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? ink;
  final Color? rule;
  final bool last;

  const ActionRow({
    super.key,
    required this.icon,
    required this.label,
    this.note,
    this.trailing,
    this.onTap,
    this.ink,
    this.rule,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = ink ?? AppTheme.inkOf(context);
    return InkWell(
      onTap: onTap == null
          ? null
          : () {
              tapFeedback();
              onTap!();
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: last
            ? null
            : BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: rule ?? AppTheme.ruleOf(context)),
                ),
              ),
        child: Row(
          children: [
            SizedBox(width: 36, child: Icon(icon, size: 23, color: c)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: text.titleMedium?.copyWith(color: c)),
                  if (note != null)
                    Text(
                      note!,
                      style: text.bodySmall?.copyWith(
                        color: ink == null ? null : c.withValues(alpha: 0.8),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 12), trailing!],
          ],
        ),
      ),
    );
  }
}

class SwitchRow extends StatelessWidget {
  final String label;
  final String? note;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? ink;
  final Color? paper;
  final Color? rule;
  final bool last;

  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
    this.ink,
    this.paper,
    this.rule,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = ink ?? AppTheme.inkOf(context);
    final p = paper ?? Theme.of(context).colorScheme.surface;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null
            ? null
            : () {
                tapFeedback();
                onChanged!(!value);
              },
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: last
              ? null
              : BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: rule ?? AppTheme.ruleOf(context)),
                  ),
                ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: text.titleMedium?.copyWith(color: c)),
                    if (note != null)
                      Text(
                        note!,
                        style: text.bodySmall?.copyWith(
                          color: ink == null ? null : c.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              CupertinoSwitch(
                value: value,
                onChanged: onChanged,
                activeTrackColor: c,
                inactiveTrackColor: c.withValues(alpha: 0.28),
                thumbColor: p,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Type a number straight into the form; saved as it's typed.
class NumberRow extends StatefulWidget {
  final String label;
  final String? note;
  final String prefix;
  final String suffix;
  final double value;
  final ValueChanged<double> onChanged;

  /// Zero is allowed (a base fare can be free; a gas price can't).
  final bool allowZero;
  final Color? ink;
  final Color? rule;
  final Widget? below;

  const NumberRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
    this.prefix = '',
    this.suffix = '',
    this.allowZero = false,
    this.ink,
    this.rule,
    this.below,
  });

  @override
  State<NumberRow> createState() => _NumberRowState();
}

class _NumberRowState extends State<NumberRow> {
  late final _text = TextEditingController(text: _show(widget.value));
  late final _focus = FocusNode()..addListener(_onFocus);

  static String _show(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  void _onFocus() {
    if (_focus.hasFocus) {
      _text.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _text.text.length,
      );
    } else {
      // Blank or not a number: put back what is actually in use.
      _text.text = _show(widget.value);
    }
  }

  @override
  void didUpdateWidget(NumberRow old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && old.value != widget.value) {
      _text.text = _show(widget.value);
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = widget.ink ?? AppTheme.inkOf(context);
    final unit = text.bodyMedium?.copyWith(color: c.withValues(alpha: 0.8));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: widget.rule ?? AppTheme.ruleOf(context)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.label,
                      style: text.titleMedium?.copyWith(color: c),
                    ),
                    if (widget.note != null)
                      Text(
                        widget.note!,
                        style: text.bodySmall?.copyWith(
                          color: widget.ink == null
                              ? null
                              : c.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: _focus.requestFocus,
                child: Container(
                  height: 44,
                  width: 132,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: c.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(AppTheme.corner),
                  ),
                  child: Row(
                    children: [
                      if (widget.prefix.isNotEmpty)
                        Text(widget.prefix, style: unit),
                      Expanded(
                        child: Semantics(
                          label: widget.label,
                          child: TextField(
                            controller: _text,
                            focusNode: _focus,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d{0,4}\.?\d{0,2}'),
                              ),
                            ],
                            textAlign: TextAlign.center,
                            style: text.titleMedium?.copyWith(
                              color: c,
                              fontFeatures: AppTheme.tabular,
                            ),
                            cursorColor: c,
                            decoration: const InputDecoration(
                              isCollapsed: true,
                              border: InputBorder.none,
                            ),
                            onChanged: (s) {
                              final v = double.tryParse(s);
                              if (v == null || (v <= 0 && !widget.allowZero)) {
                                return;
                              }
                              widget.onChanged(v);
                            },
                            onSubmitted: (_) => _focus.unfocus(),
                            onTapOutside: (_) => _focus.unfocus(),
                          ),
                        ),
                      ),
                      if (widget.suffix.isNotEmpty)
                        Text(widget.suffix, style: unit),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ?widget.below,
        ],
      ),
    );
  }
}

/// Asks before something that can't be undone.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog.adaptive(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            action,
            style: TextStyle(color: AppTheme.dangerOf(ctx)),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
