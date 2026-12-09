import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:material_ui/material_ui.dart';

class DashboardColors {
  const DashboardColors._({
    required this.page,
    required this.faint,
    required this.line,
    required this.stop,
    required this.onStop,
  });

  factory DashboardColors.of(BuildContext context) {
    final colorScheme = context.colorScheme;
    final dark = colorScheme.brightness == Brightness.dark;
    return DashboardColors._(
      page: SurfaceLevel.page.colorOf(colorScheme),
      faint: Color(dark ? 0xFF1C1C1C : 0xFFF0F0F0),
      line: Color(dark ? 0xFF2E2E2E : 0xFFE0E0E0),
      stop: Color(dark ? 0xFFFF3B30 : 0xFFD7000F),
      onStop: Color(dark ? 0xFF0A0A0A : 0xFFFFFFFF),
    );
  }

  final Color page;

  /// A block not chosen, and the fill of one that cannot be pressed.
  final Color faint;

  /// Under a bar that fills, and between the rows of an editable list.
  final Color line;

  /// The one red: stopping while the core runs, and warnings.
  final Color stop;
  final Color onStop;
}

final _groupedFormat = NumberFormat.decimalPattern('en');

/// Grouped digits, as the design shows them, until they outgrow a third of a
/// phone's width.
String dashboardCount(int count) =>
    count < 100000 ? _groupedFormat.format(count) : count.compact;

String dashboardTraffic(num bytes) {
  final show = bytes.traffic;
  return '${show.value} ${show.unit}';
}

/// The dashboard's text roles; every figure reads in tabular digits.
abstract final class DashboardText {
  static TextStyle label(BuildContext context, {Color? color}) =>
      AppTextStyle.custom(context, size: 13, leading: 17).toTabular.copyWith(
        color: color ?? context.colorScheme.onSurfaceVariant,
      );

  static TextStyle value(BuildContext context, {Color? color}) =>
      AppTextStyle.custom(
        context,
        size: 15,
        leading: 19,
        weight: FontWeight.w600,
      ).toTabular.copyWith(color: color ?? context.colorScheme.onSurface);

  static TextStyle body(BuildContext context, {Color? color}) =>
      AppTextStyle.custom(
        context,
        size: 15,
        leading: 19,
      ).toTabular.copyWith(color: color ?? context.colorScheme.onSurface);

  static TextStyle muted(BuildContext context) =>
      body(context, color: context.colorScheme.onSurfaceVariant);

  static TextStyle lead(BuildContext context, {bool emphasized = false}) =>
      AppTextStyle.custom(
        context,
        size: 20,
        leading: 24,
        weight: emphasized ? FontWeight.w600 : FontWeight.w400,
      ).toTabular.copyWith(color: context.colorScheme.onSurface);

  static TextStyle status(BuildContext context) => AppTextStyle.custom(
    context,
    size: 13,
    leading: 17,
    weight: FontWeight.w600,
  ).copyWith(color: context.colorScheme.onSurface);

  static TextStyle heading(BuildContext context) => AppTextStyle.custom(
    context,
    size: 20,
    leading: 24,
    weight: FontWeight.w700,
  ).toTabular.copyWith(color: context.colorScheme.onSurface);

  static TextStyle uptime(BuildContext context) => AppTextStyle.custom(
    context,
    size: 15,
    leading: 20,
    weight: FontWeight.w500,
  ).toTabular.copyWith(color: context.colorScheme.onSurfaceVariant);

  static TextStyle link(BuildContext context) => value(
    context,
  ).copyWith(decoration: TextDecoration.underline, decorationThickness: 1);

  static TextStyle smallLink(BuildContext context) =>
      AppTextStyle.custom(
        context,
        size: 13,
        leading: 17,
        weight: FontWeight.w600,
      ).copyWith(
        color: context.colorScheme.onSurface,
        decoration: TextDecoration.underline,
        decorationThickness: 1,
      );

  static TextStyle brand(BuildContext context) => AppTextStyle.custom(
    context,
    size: 17,
    leading: 22,
    weight: FontWeight.w700,
  ).copyWith(color: context.colorScheme.onSurface, letterSpacing: -0.34);

  static TextStyle unit(BuildContext context) => value(context);

  static TextStyle figure(BuildContext context, double size, {Color? color}) =>
      _bold(context, size, color: color);

  static TextStyle headline(
    BuildContext context,
    double size, {
    Color? color,
  }) => _bold(context, size, color: color);

  static TextStyle _bold(BuildContext context, double size, {Color? color}) =>
      AppTextStyle.custom(
        context,
        size: size,
        leading: size,
        weight: FontWeight.w700,
      ).toTabular.copyWith(
        color: color ?? context.colorScheme.onSurface,
        letterSpacing: -0.02 * size,
      );
}
