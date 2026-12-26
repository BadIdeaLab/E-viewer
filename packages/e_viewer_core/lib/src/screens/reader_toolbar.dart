import 'package:flutter/material.dart';

import '../reader_preferences.dart';

/// Paints an overlay on the same paper as the book, without insetting its view.
class ReaderToolbar extends StatelessWidget {
  const ReaderToolbar({
    super.key,
    required this.colors,
    required this.isTop,
    required this.child,
  });

  final ReaderColors colors;
  final bool isTop;
  final Widget child;

  // A low-contrast custom palette must not hide the controls to change it.
  Color get _controlInk {
    if (colors.contrast >= 4.5) return colors.foreground;
    final white = ReaderColors(
      foreground: Colors.white,
      background: colors.background,
    );
    return white.contrast >= 4.5 ? Colors.white : Colors.black;
  }

  @override
  Widget build(BuildContext context) {
    final paper = colors.background;
    final ink = _controlInk;
    final edge = BorderSide(width: 0, color: ink.withValues(alpha: 0.14));
    return Material(
      color: paper,
      surfaceTintColor: Colors.transparent,
      shape: isTop ? Border(bottom: edge) : Border(top: edge),
      textStyle: Theme.of(context).textTheme.bodyMedium!.copyWith(color: ink),
      child: isTop
          ? IconButtonTheme(
              data: IconButtonThemeData(
                style: IconButton.styleFrom(foregroundColor: ink),
              ),
              child: child,
            )
          : TextButtonTheme(
              data: TextButtonThemeData(
                style: TextButton.styleFrom(
                  foregroundColor: ink,
                  iconColor: ink,
                ),
              ),
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: ink,
                  inactiveTrackColor: Color.alphaBlend(
                    ink.withValues(alpha: 0.16),
                    paper,
                  ),
                  thumbColor: ink,
                  overlayColor: ink.withValues(alpha: 0.12),
                ),
                child: child,
              ),
            ),
    );
  }
}
