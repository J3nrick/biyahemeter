import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:biyahe_meter/core/theme/app_theme.dart';

void tapFeedback() => HapticFeedback.selectionClick().ignore();

const _round = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(AppTheme.control)),
);

/// The one main action on a screen.
class SolidButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// Button and lettering; the brand blue and white unless given.
  final Color? fill;
  final Color? on;

  const SolidButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.fill,
    this.on,
  });

  @override
  Widget build(BuildContext context) {
    final bg = fill ?? AppTheme.actionOf(context);
    final fg = on ?? Colors.white;
    return FilledButton(
      onPressed: onPressed,
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        minimumSize: const WidgetStatePropertyAll(Size(64, 54)),
        shape: const WidgetStatePropertyAll(_round),
        backgroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return bg.withValues(alpha: 0.4);
          if (s.contains(WidgetState.pressed)) return Color.lerp(bg, fg, 0.14);
          return bg;
        }),
        foregroundColor: WidgetStatePropertyAll(fg),
        overlayColor: WidgetStatePropertyAll(fg.withValues(alpha: 0.06)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18),
        ),
        textStyle: WidgetStatePropertyAll(
          Theme.of(context).textTheme.labelLarge,
        ),
      ),
      child: _label(label, icon),
    );
  }
}

/// A second choice next to a [SolidButton]: same size, no colour.
class SoftButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// On the page itself rather than on a white card.
  final bool onPage;

  const SoftButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.onPage = false,
  });

  @override
  Widget build(BuildContext context) => SolidButton(
    label: label,
    icon: icon,
    onPressed: onPressed,
    fill: onPage && !AppTheme.isDark(context)
        ? const Color(0xFFE6E9F0)
        : AppTheme.fillOf(context),
    on: AppTheme.inkOf(context),
  );
}

Widget _label(String label, IconData? icon) {
  final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
  if (icon == null) return text;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 19),
      const SizedBox(width: 9),
      Flexible(child: text),
    ],
  );
}

/// A round key with one icon, floating over the map.
class RoundKey extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const RoundKey({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: AppTheme.liftOf(context),
    ),
    child: IconButton(
      tooltip: tooltip,
      onPressed: () {
        tapFeedback();
        onPressed();
      },
      icon: Icon(icon, size: 21),
      style: IconButton.styleFrom(
        foregroundColor: AppTheme.inkOf(context),
        backgroundColor: AppTheme.cardOf(context),
        fixedSize: const Size.square(46),
        shape: const CircleBorder(),
      ),
    ),
  );
}

/// One of a few, side by side; the marker slides to the chosen one.
class Segments<T> extends StatelessWidget {
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// On the page itself rather than on a white card.
  final bool onPage;

  const Segments({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.onPage = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.titleSmall;
    final dark = AppTheme.isDark(context);
    final keys = options.keys.toList();
    final at = keys.indexOf(value);
    final move = AppTheme.motion(context, const Duration(milliseconds: 220));

    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: onPage && !dark
            ? const Color(0xFFE6E9F0)
            : AppTheme.fillOf(context),
        borderRadius: BorderRadius.circular(AppTheme.control),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: move,
              curve: Curves.easeOutCubic,
              alignment: Alignment(
                keys.length < 2 ? 0 : at / (keys.length - 1) * 2 - 1,
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / keys.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF3B4354) : Colors.white,
                    borderRadius: BorderRadius.circular(AppTheme.control - 3),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.navy.withValues(alpha: 0.12),
                        blurRadius: 5,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final MapEntry(:key, value: label) in options.entries)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: key == value,
                    inMutuallyExclusiveGroup: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (key == value) return;
                        tapFeedback();
                        onChanged(key);
                      },
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Center(
                          heightFactor: 1,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: AnimatedDefaultTextStyle(
                                duration: move,
                                style: style!.copyWith(
                                  color: key == value
                                      ? AppTheme.inkOf(context)
                                      : AppTheme.mutedOf(context),
                                ),
                                child: Text(label, maxLines: 1),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// − 4 +
class CountStepper extends StatelessWidget {
  final int count;
  final int min, max;
  final ValueChanged<int> onChanged;

  /// What is being counted, for screen readers: "people".
  final String noun;

  /// On the navy panel.
  final bool onNavy;

  const CountStepper({
    super.key,
    required this.count,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.noun,
    this.onNavy = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = onNavy ? Colors.white : AppTheme.inkOf(context);
    final fill = onNavy ? const Color(0x24FFFFFF) : AppTheme.fillOf(context);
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
        backgroundColor: fill,
        disabledBackgroundColor: fill,
        fixedSize: const Size.square(46),
        padding: EdgeInsets.zero,
        shape: _round,
      ),
      icon: Icon(icon, size: 18),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        key(CupertinoIcons.minus, 'Fewer $noun', count - 1),
        SizedBox(
          width: 42,
          child: Text(
            '$count',
            textAlign: TextAlign.center,
            semanticsLabel: '$count $noun',
            style: AppTheme.figure(21, color: c),
          ),
        ),
        key(CupertinoIcons.plus, 'More $noun', count + 1),
      ],
    );
  }
}

/// Rows that belong together: one card, a hairline between them.
class Group extends StatelessWidget {
  final String? title;
  final List<Widget> children;

  /// Inside a white sheet rather than on the page.
  final bool onCard;

  /// Where the hairlines start; past the icon when rows have one.
  final double indent;

  const Group({
    super.key,
    required this.children,
    this.title,
    this.onCard = false,
    this.indent = 16,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (title != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 26, 4, 10),
          child: Text(title!, style: Theme.of(context).textTheme.titleLarge),
        ),
      Material(
        color: onCard ? AppTheme.fillOf(context) : AppTheme.cardOf(context),
        borderRadius: BorderRadius.circular(AppTheme.group),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, row) in children.indexed) ...[
              if (i > 0)
                Padding(
                  padding: EdgeInsets.only(left: indent),
                  child: Divider(
                    color: onCard && AppTheme.isDark(context)
                        ? const Color(0xFF343B4A)
                        : AppTheme.ruleOf(context),
                  ),
                ),
              row,
            ],
          ],
        ),
      ),
    ],
  );
}

const _rowPad = EdgeInsets.symmetric(horizontal: 16, vertical: 11);

Widget _names(BuildContext context, String label, String? note, {Color? ink}) {
  final text = Theme.of(context).textTheme;
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: text.titleMedium?.copyWith(color: ink)),
      if (note != null)
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Text(note, style: text.bodySmall),
        ),
    ],
  );
}

/// Name on the left, amount on the right.
class LedgerRow extends StatelessWidget {
  final String label;
  final String value;
  final String? note;

  const LedgerRow(this.label, this.value, {super.key, this.note});

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: _rowPad,
      child: Row(
        children: [
          Expanded(child: _names(context, label, note)),
          const SizedBox(width: 12),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: AppTheme.tabular,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A row that goes somewhere or does something.
class ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? note;
  final Widget? trailing;
  final VoidCallback? onTap;

  const ActionRow({
    super.key,
    required this.icon,
    required this.label,
    this.note,
    this.trailing,
    this.onTap,
  });

  /// Lines up the group's hairlines with the words.
  static const indent = 52.0;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap == null
        ? null
        : () {
            tapFeedback();
            onTap!();
          },
    child: Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: _rowPad,
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Icon(icon, size: 22, color: AppTheme.accentOf(context)),
            ),
          ),
          Expanded(child: _names(context, label, note)),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    ),
  );
}

class SwitchRow extends StatelessWidget {
  final String label;
  final String? note;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const SwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.note,
  });

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onChanged == null
          ? null
          : () {
              tapFeedback();
              onChanged!(!value);
            },
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        padding: const EdgeInsets.fromLTRB(16, 9, 12, 9),
        child: Row(
          children: [
            Expanded(child: _names(context, label, note)),
            const SizedBox(width: 12),
            CupertinoSwitch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: AppTheme.actionOf(context),
              inactiveTrackColor: AppTheme.isDark(context)
                  ? const Color(0xFF454D5E)
                  : const Color(0xFFCDD2DB),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Where you type: a quiet box that lights up blue while in use.
class FieldBox extends StatefulWidget {
  final Widget child;
  final double? width;
  final VoidCallback? onTap;

  const FieldBox({super.key, required this.child, this.width, this.onTap});

  @override
  State<FieldBox> createState() => _FieldBoxState();
}

class _FieldBoxState extends State<FieldBox> {
  bool _on = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (v) => setState(() => _on = v),
    child: GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: AppTheme.motion(context, const Duration(milliseconds: 140)),
        height: 44,
        width: widget.width,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: AppTheme.isDark(context)
              ? const Color(0xFF2C3240)
              : const Color(0xFFEDF0F5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _on ? AppTheme.accentOf(context) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: widget.child,
      ),
    ),
  );
}

/// Type a number straight into the row; saved as it's typed.
class NumberRow extends StatefulWidget {
  final String label;
  final String? note;
  final String prefix;
  final String suffix;
  final double value;
  final ValueChanged<double> onChanged;

  /// Zero is allowed (a base fare can be free; a gas price can't).
  final bool allowZero;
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
    final unit = text.bodyMedium?.copyWith(color: AppTheme.mutedOf(context));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: _names(context, widget.label, widget.note)),
              const SizedBox(width: 12),
              FieldBox(
                width: 124,
                onTap: _focus.requestFocus,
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
                            fontWeight: FontWeight.w600,
                            fontFeatures: AppTheme.tabular,
                          ),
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
