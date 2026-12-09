import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'edit.dart';
import 'layout.dart';
import 'style.dart';
import 'widget_registry.dart';
import 'widgets/card.dart';
import 'widgets/core_status_button.dart';
import 'widgets/widgets.dart';

class DashboardView extends ConsumerStatefulWidget {
  const DashboardView({super.key, this.platform});

  /// The host's platform when null.
  final SupportPlatform? platform;

  @override
  ConsumerState<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends ConsumerState<DashboardView> {
  final _cardKeys = <DashboardWidget, GlobalKey>{};

  void _setEditing(bool editing) {
    ref.read(dashboardEditingProvider.notifier).value = editing;
  }

  GlobalKey _cardKeyOf(DashboardWidget widget) =>
      _cardKeys.putIfAbsent(widget, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    final platform = widget.platform ?? SupportPlatform.currentPlatform;
    final viewSize = ref.watch(viewSizeProvider);
    final sideWidth = ref.watch(sideWidthProvider);
    final scale = math.max(1.0, MediaQuery.textScalerOf(context).scale(1));
    final size = Size(viewSize.width - sideWidth, viewSize.height) / scale;
    final editable = !DashboardDensity.of(size).isDesktop;
    final editing = ref.watch(dashboardEditingProvider);
    if (editing && !editable) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setEditing(false);
      });
    }
    final viewMode = ref.watch(viewModeProvider);
    // The provider learns a resize a frame late, too late for the modules.
    final body = LayoutBuilder(
      builder: (context, constraints) {
        final density = DashboardDensity.of(constraints.biggest / scale);
        return DashboardDensityScope(
          density: density,
          scale: scale,
          grid: SwissGrid.of(constraints.maxWidth),
          child: density.isDesktop
              ? _DesktopDashboard(platform: platform)
              : _MobileDashboard(
                  platform: platform,
                  editing: editing && editable,
                  cardKeyOf: _cardKeyOf,
                  onEdit: () => _setEditing(true),
                  onDone: () => _setEditing(false),
                ),
        );
      },
    );
    final page = DashboardColors.of(context).page;
    return Material(
      color: page,
      child: TopInsetScope(
        inset: 0,
        child: viewMode == ViewMode.mobile
            ? SafeArea(bottom: false, child: body)
            : body,
      ),
    );
  }
}

const _tierTop = 24.0;
const _tierBottom = 56.0;
const _rowGap = 32.0;

/// Four rows on the window's grid, each under a rule: where the traffic
/// leaves and the start square, how it is routed, how the network fares,
/// and the details.
class _DesktopDashboard extends StatelessWidget {
  const _DesktopDashboard({required this.platform});

  final SupportPlatform platform;

  @override
  Widget build(BuildContext context) {
    final grid = DashboardDensityScope.gridOf(context);
    final takeover = DashboardWidget.networkTakeover.platforms.contains(
      platform,
    );
    return Theme(
      data: Theme.of(context).copyWith(
        hoverColor: context.colorScheme.onSurface.withValues(alpha: 0.06),
        focusColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
      ),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          grid.margin,
          0,
          grid.margin,
          64 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Tier(
              top: 20,
              bottom: 48,
              child: RepaintBoundary(child: CurrentOutboundCard()),
            ),
            _Tier(
              child: _GridRow(
                items: [
                  (6, const OutboundModeCard()),
                  if (takeover) ...[
                    (3, const NetworkTakeoverTile(TakeoverSwitch.systemProxy)),
                    (3, const NetworkTakeoverTile(TakeoverSwitch.tun)),
                  ] else
                    (3, const VpnTile()),
                ],
              ),
            ),
            const _Tier(
              child: _GridRow(
                items: [
                  (3, SpeedCard(direction: TrafficDirection.upload)),
                  (3, SpeedCard(direction: TrafficDirection.download)),
                  (3, ServiceStatusCard()),
                  (3, ConnectionStatsCard()),
                ],
              ),
            ),
            const _Tier(
              bottom: 0,
              child: _GridRow(
                items: [
                  (6, ProxyGroupsCard()),
                  (3, ProfilesCard()),
                  (3, DeviceCard()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tier extends StatelessWidget {
  const _Tier({
    this.top = _tierTop,
    this.bottom = _tierBottom,
    required this.child,
  });

  final double top;
  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(top: top, bottom: bottom),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.colorScheme.onSurface)),
      ),
      child: child,
    );
  }
}

/// Lays modules out by how many of the twelve columns each spans, wrapping
/// to a new line at the end of the twelve. A narrow window gives what is a
/// quarter wide half the row, and what is half wide all of it.
class _GridRow extends StatelessWidget {
  const _GridRow({required this.items});

  final List<(int, Widget)> items;

  @override
  Widget build(BuildContext context) {
    final grid = DashboardDensityScope.gridOf(context);
    final rows = <List<(int, Widget)>>[[]];
    var used = 0;
    for (final (span, child) in items) {
      final columns = grid.pairsQuarters ? math.min(12, span * 2) : span;
      if (used + columns > 12) {
        rows.add([]);
        used = 0;
      }
      rows.last.add((columns, child));
      used += columns;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: _rowGap,
      children: [
        for (final row in rows)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: grid.gutter,
            children: [
              for (final (index, (columns, child)) in row.indexed)
                if (index == row.length - 1 &&
                    row.fold(0, (sum, item) => sum + item.$1) == 12)
                  Expanded(child: RepaintBoundary(child: child))
                else
                  SizedBox(
                    width: grid.span(columns),
                    child: RepaintBoundary(child: child),
                  ),
            ],
          ),
      ],
    );
  }
}

class _MobileDashboard extends ConsumerWidget {
  const _MobileDashboard({
    required this.platform,
    required this.editing,
    required this.cardKeyOf,
    required this.onEdit,
    required this.onDone,
  });

  final SupportPlatform platform;
  final bool editing;
  final GlobalKey Function(DashboardWidget widget) cardKeyOf;
  final VoidCallback onEdit;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(
      dashboardStateProvider.select((state) => state.dashboardWidgets),
    );
    final widgets = [
      for (final widget in saved)
        if (widget.platforms.contains(platform)) widget,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = dashboardMobileSideOf(constraints.maxWidth);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: side),
              child: _MobileHeader(
                editing: editing,
                shownCount: widgets.length,
                onEdit: onEdit,
              ),
            ),
            Expanded(
              child: editing
                  ? CustomScrollView(
                      slivers: [
                        DashboardEditor(
                          platform: platform,
                          widgets: widgets,
                          padding: EdgeInsets.fromLTRB(side, 0, side, 16),
                          onDone: onDone,
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(side, 0, side, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final widget in widgets)
                            RepaintBoundary(
                              key: cardKeyOf(widget),
                              child: widget.card,
                            ),
                        ],
                      ),
                    ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                side,
                12,
                side,
                (editing ? 20 : 12) + context.bottomInset,
              ),
              child: editing
                  ? DashboardDoneBar(onDone: onDone)
                  : Align(
                      alignment: Alignment.centerRight,
                      child: DashboardStartButton.square(
                        size: 80 * DashboardDensityScope.scaleOf(context),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// The brand and what the proxy is doing, with the way into edit mode; in
/// edit mode, its title and how many modules show.
class _MobileHeader extends StatelessWidget {
  const _MobileHeader({
    required this.editing,
    required this.shownCount,
    required this.onEdit,
  });

  final bool editing;
  final int shownCount;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final children = editing
        ? [
            Expanded(
              child: Text(
                appLocalizations.editDashboard,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.brand(context),
              ),
            ),
            Text(
              appLocalizations.dashboardShownCount(shownCount),
              style: DashboardText.label(context),
            ),
          ]
        : [
            Flexible(
              flex: 2,
              child: Text(
                appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.brand(context),
              ),
            ),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: coreLib == null
                    ? const CoreStatusButton(showUptime: false)
                    : const RunStatus(showUptime: false),
              ),
            ),
            DashboardLink(
              label: appLocalizations.edit,
              minHeight: 44,
              onTap: onEdit,
            ),
          ];
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: 56 * DashboardDensityScope.scaleOf(context),
      ),
      child: Row(spacing: 16, children: children),
    );
  }
}
