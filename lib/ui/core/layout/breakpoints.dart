import 'package:flutter/widgets.dart';

/// Window size classes (Material 3). Every screen picks its layout from the
/// available width, so phones, tablets (portrait and landscape) and
/// split-screen all get a layout that fits.
enum WindowSize {
  /// Phones in portrait. Bottom navigation, one column.
  compact,

  /// Small tablets, tablets in portrait, phones in landscape. Navigation
  /// rail, more grid columns.
  medium,

  /// Tablets in landscape and larger. Extended rail, side panels.
  expanded;

  static WindowSize of(BuildContext context) => fromWidth(MediaQuery.sizeOf(context).width);

  static WindowSize fromWidth(double width) => width < 600
      ? WindowSize.compact
      : width < 1024
          ? WindowSize.medium
          : WindowSize.expanded;

  bool get isCompact => this == WindowSize.compact;
  bool get isExpanded => this == WindowSize.expanded;
  bool get isTabletOrLarger => this != WindowSize.compact;

  /// Horizontal page padding.
  double get gutter => switch (this) { compact => 16, medium => 24, expanded => 32 };
}

/// Keeps content readable on very wide screens (same 1320px cap as the website).
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.maxWidth = 1320});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

/// Grid column count for product cards at a given content width.
int productColumns(double width) => switch (width) {
      < 360 => 2,
      < 600 => 2,
      < 840 => 3,
      < 1100 => 4,
      _ => 5,
    };
