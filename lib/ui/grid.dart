import 'dart:math' as math;

/// Twelve columns from [narrowWidth] up, four on a phone.
class SwissGrid {
  const SwissGrid._(this.width, this.margin, this.gutter);

  factory SwissGrid.of(double width) {
    final (margin, gutter) = width >= wideWidth
        ? (64.0, 24.0)
        : width >= mediumWidth
        ? (32.0, 16.0)
        : width >= narrowWidth
        ? (24.0, 16.0)
        : (20.0, 12.0);
    return SwissGrid._(width, margin, gutter);
  }

  static const wideWidth = 1040.0;
  static const mediumWidth = 860.0;
  static const narrowWidth = 640.0;

  final double width;
  final double margin;
  final double gutter;

  int get columns => width < narrowWidth ? 4 : 12;

  bool get isWide => width >= wideWidth;

  bool get pairsQuarters => width < mediumWidth;

  double get content => math.max(0, width - margin * 2);

  double get column =>
      math.max(0, (content - gutter * (columns - 1)) / columns);

  double span(int count) => column * count + gutter * (count - 1);
}
