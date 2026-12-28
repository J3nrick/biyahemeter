import 'package:flutter/material.dart';

/// A fare on number drums: each digit rolls up on its own when it changes, so
/// only the centavos move until the pesos tick over.
class RollingFare extends StatelessWidget {
  final String text;
  final TextStyle style;

  const RollingFare({super.key, required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);
    final chars = text.characters.toList();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < chars.length; i++)
          _slot(chars[i], chars.length - i, duration),
      ],
    );
  }

  /// Keyed by position from the right so ₱9.99 → ₱10.00 keeps the decimals
  /// aligned and only adds a slot on the left.
  Widget _slot(String c, int fromRight, Duration duration) {
    // The widest digit fixes the slot, so the row never jitters. Set a little
    // tight: the lettering has room built in on both sides.
    final widest = style.copyWith(
      letterSpacing: (style.fontSize ?? 14) * -0.055,
    );
    if (!RegExp(r'\d').hasMatch(c)) {
      return KeyedSubtree(
        key: ValueKey(fromRight),
        // The peso sign stands smaller and to the top, like a price tag.
        child: c == '₱'
            ? Padding(
                padding: EdgeInsets.only(
                  right: (style.fontSize ?? 14) * 0.05,
                  bottom: (style.fontSize ?? 14) * 0.26,
                ),
                child: Text(
                  c,
                  key: ValueKey(c),
                  style: style.copyWith(fontSize: (style.fontSize ?? 14) * 0.52),
                ),
              )
            : Text(c, key: ValueKey(c), style: style),
      );
    }
    return ClipRect(
      key: ValueKey(fromRight),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(opacity: 0, child: Text('8', style: widest)),
          AnimatedSwitcher(
            duration: duration,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) {
              final incoming = child.key == ValueKey(c);
              return SlideTransition(
                position: Tween<Offset>(
                  begin: Offset(0, incoming ? 1 : -1),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              );
            },
            child: Text(c, key: ValueKey(c), style: style),
          ),
        ],
      ),
    );
  }
}
