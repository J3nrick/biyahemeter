import 'package:flutter/material.dart';

/// A fare on number drums: each digit rolls up on its own when it changes, so
/// only the centavos move until the pesos tick over. The pesos lead; the sign
/// and the centavos are set smaller and quieter around them.
class RollingFare extends StatelessWidget {
  final String text;

  /// How the pesos look; needs a font size.
  final TextStyle style;

  const RollingFare({super.key, required this.text, required this.style});

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);
    final chars = text.characters.toList();
    final point = text.lastIndexOf('.');
    final size = style.fontSize ?? 14;
    final quiet = style.copyWith(
      fontSize: size * 0.58,
      fontWeight: FontWeight.w500,
      letterSpacing: size * 0.58 * -0.03,
      color: style.color?.withValues(alpha: 0.72),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        for (var i = 0; i < chars.length; i++)
          _slot(
            chars[i],
            chars.length - i,
            point >= 0 && i >= point ? quiet : style,
            quiet,
            duration,
          ),
      ],
    );
  }

  /// Keyed by position from the right so ₱9.99 → ₱10.00 keeps the decimals
  /// aligned and only adds a slot on the left.
  Widget _slot(
    String c,
    int fromRight,
    TextStyle style,
    TextStyle quiet,
    Duration duration,
  ) {
    if (!RegExp(r'\d').hasMatch(c)) {
      return KeyedSubtree(
        key: ValueKey(fromRight),
        child: Padding(
          padding: EdgeInsets.only(
            right: c == '₱' ? (style.fontSize ?? 14) * 0.06 : 0,
          ),
          child: Text(c, key: ValueKey(c), style: c == '₱' ? quiet : style),
        ),
      );
    }
    return ClipRect(
      key: ValueKey(fromRight),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The widest digit fixes the slot, so the row never jitters.
          Opacity(opacity: 0, child: Text('8', style: style)),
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
