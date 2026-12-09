import 'dart:math' as math;

import 'package:fl_clash/ui/grid.dart';
import 'package:material_ui/material_ui.dart';

const _mobileMaxWidth = 560.0;

/// The mobile cards and their editor share one centered column.
double dashboardMobileSideOf(double width) =>
    math.max(SwissGrid.of(width).margin, (width - _mobileMaxWidth) / 2);

enum DashboardDensity {
  standard,
  compact,
  mobile;

  bool get isDesktop => this != mobile;

  bool get isCompact => this == compact;

  static DashboardDensity of(Size size) {
    if (size.width < SwissGrid.narrowWidth) {
      return mobile;
    }
    return size.width < SwissGrid.wideWidth ? compact : standard;
  }
}

/// Every fixed height on the dashboard grows by [scale] so its text fits.
class DashboardDensityScope extends InheritedWidget {
  const DashboardDensityScope({
    super.key,
    required this.density,
    required this.scale,
    this.grid,
    required super.child,
  });

  final DashboardDensity density;
  final double scale;
  final SwissGrid? grid;

  static DashboardDensityScope? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DashboardDensityScope>();

  static DashboardDensity of(BuildContext context) =>
      _of(context)?.density ?? DashboardDensity.mobile;

  static double scaleOf(BuildContext context) => _of(context)?.scale ?? 1;

  static SwissGrid gridOf(BuildContext context) =>
      _of(context)?.grid ?? SwissGrid.of(MediaQuery.sizeOf(context).width);

  @override
  bool updateShouldNotify(DashboardDensityScope oldWidget) =>
      density != oldWidget.density ||
      scale != oldWidget.scale ||
      grid?.width != oldWidget.grid?.width;
}

double dashboardSizeOf(
  DashboardDensity density, {
  required double wide,
  required double compact,
  required double mobile,
}) => switch (density) {
  DashboardDensity.standard => wide,
  DashboardDensity.compact => compact,
  DashboardDensity.mobile => mobile,
};
