import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';

const _minSpeedScale = 8 * 1024.0;

enum TrafficDirection {
  upload,
  download;

  num of(Traffic traffic) => this == upload ? traffic.up : traffic.down;

  Glyph get glyph => this == upload ? AppGlyphs.arrowUp : AppGlyphs.arrowDown;

  String labelOf(BuildContext context) => this == upload
      ? context.appLocalizations.upload
      : context.appLocalizations.download;
}

class _SpeedChart extends StatelessWidget {
  const _SpeedChart({required this.direction, required this.traffics});

  final TrafficDirection direction;
  final FixedList<Traffic> traffics;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LineChart(
        values: [
          for (final traffic in traffics.list) direction.of(traffic).toDouble(),
        ],
        revision: traffics.revision,
        capacity: traffics.maxLength,
        minScale: _minSpeedScale,
        baselineRatio: 1,
        color: context.colorScheme.onSurface,
      ),
    );
  }
}

class _DirectionLabel extends StatelessWidget {
  const _DirectionLabel({required this.direction});

  final TrafficDirection direction;

  @override
  Widget build(BuildContext context) {
    final style = DashboardText.label(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        GlyphIcon(direction.glyph, size: 14, color: style.color),
        Flexible(
          child: Text(
            direction.labelOf(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// One direction a quarter wide: its speed over the line of the last
/// minute, with the peak above and the total below.
class SpeedCard extends ConsumerWidget {
  const SpeedCard({super.key, required this.direction});

  final TrafficDirection direction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final density = DashboardDensityScope.of(context);
    final scale = DashboardDensityScope.scaleOf(context);
    final appLocalizations = context.appLocalizations;
    final traffics = ref.watch(trafficsProvider);
    final total = ref.watch(
      totalTrafficProvider.select((state) => direction.of(state)),
    );
    final peak = traffics.list.fold<num>(
      0,
      (peak, traffic) => math.max(peak, direction.of(traffic)),
    );
    final speed = direction.of(traffics.list.safeLast(const Traffic())).traffic;
    final label = DashboardText.label(context);
    return DashboardCard(
      semanticLabel: direction.labelOf(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 16,
            children: [
              _DirectionLabel(direction: direction),
              Expanded(
                child: Text(
                  appLocalizations.trafficPeak('${dashboardTraffic(peak)}/s'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: label,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: DashboardFigure(
              value: speed.value,
              unit: '${speed.unit}/s',
              size: dashboardSizeOf(density, wide: 32, compact: 28, mobile: 24),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 40 * scale,
            child: _SpeedChart(direction: direction, traffics: traffics),
          ),
          const SizedBox(height: 8),
          Text(
            appLocalizations.trafficTotal(dashboardTraffic(total)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: label,
          ),
        ],
      ),
    );
  }
}

/// The phone's module: both directions side by side, two columns each.
class NetworkSpeedCard extends ConsumerWidget {
  const NetworkSpeedCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final traffics = ref.watch(trafficsProvider);
    final latest = traffics.list.safeLast(const Traffic());
    final grid = DashboardDensityScope.gridOf(context);
    final scale = DashboardDensityScope.scaleOf(context);
    return DashboardCard(
      semanticLabel: context.appLocalizations.networkSpeed,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: grid.gutter,
        children: [
          for (final direction in TrafficDirection.values)
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _DirectionLabel(direction: direction),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: DashboardFigure(
                      value: direction.of(latest).traffic.value,
                      unit: '${direction.of(latest).traffic.unit}/s',
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 24 * scale,
                    child: _SpeedChart(
                      direction: direction,
                      traffics: traffics,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
