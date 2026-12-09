import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/service_probe.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/features/features.dart';
import 'package:fl_clash/features/ip_quality/labels.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/probe_start_hold.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/dashboard/widgets/core_status_button.dart';
import 'package:fl_clash/views/dashboard/widgets/profile_detail.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'profiles.dart';

const _ipMask = '*****';

enum DashboardRunState {
  running,
  suspended,
  stopped,
  connecting,
  coreFailed,
  noProfile,
}

/// What the dashboard shows the proxy doing. A desktop Core runs apart from
/// the app, so its start and its failure come before whether the proxy runs.
DashboardRunState watchRunState(WidgetRef ref) {
  if (!ref.watch(profilesProvider.select((state) => state.isNotEmpty))) {
    return DashboardRunState.noProfile;
  }
  if (coreLib == null) {
    switch (ref.watch(coreStatusProvider)) {
      case CoreStatus.connecting:
        return DashboardRunState.connecting;
      case CoreStatus.disconnected:
        return DashboardRunState.coreFailed;
      case CoreStatus.connected:
        break;
    }
  }
  final isStart = ref.watch(isStartProvider);
  if (isStart && ref.watch(suspendProvider)) {
    return DashboardRunState.suspended;
  }
  return isStart ? DashboardRunState.running : DashboardRunState.stopped;
}

/// Where proxied traffic leaves: the region set large over the route to it
/// and the facts of its address, with the start square beside them on
/// desktop. A phone keeps its start square at the foot of the page instead.
class CurrentOutboundCard extends ConsumerStatefulWidget {
  const CurrentOutboundCard({super.key});

  @override
  ConsumerState<CurrentOutboundCard> createState() =>
      _CurrentOutboundCardState();
}

class _CurrentOutboundCardState extends ConsumerState<CurrentOutboundCard>
    with ProbeStartHold<CurrentOutboundCard> {
  late final OutboundIpProbe _probe;

  @override
  void initState() {
    super.initState();
    _probe = ref.read(outboundIpProbeProvider.notifier)..watch(routedOutbound);
  }

  @override
  void dispose() {
    _probe.unwatch(routedOutbound);
    super.dispose();
  }

  void _refresh(String? ip) {
    _probe.refresh(const [routedOutbound]);
    if (ip != null && ref.read(ipQualityProvider(ip)).hasError) {
      ref.invalidate(ipQualityProvider(ip));
    }
  }

  @override
  Widget build(BuildContext context) {
    final density = DashboardDensityScope.of(context);
    final grid = DashboardDensityScope.gridOf(context);
    final runState = watchRunState(ref);
    final active =
        runState == DashboardRunState.running ||
        runState == DashboardRunState.suspended;
    final entry = ref.watch(
      outboundIpProbeProvider.select((state) => state.entryOf(routedOutbound)),
    );
    final ipInfo = active ? entry.value : null;
    final failed =
        active && shownPhase(entry) == ProbePhase.failed && ipInfo == null;
    final qualityState = ipInfo == null
        ? null
        : ref.watch(ipQualityProvider(ipInfo.ip));
    final quality = qualityState?.value;
    final qualityLoading =
        qualityState != null && quality == null && qualityState.isLoading;
    final group = ref.watch(
      visibleGroupsStateProvider.select(
        (state) => state.value.firstOrNull?.name,
      ),
    );
    final node = group == null
        ? null
        : ref.watch(selectedProxyNameProvider(group));
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final mute = colorScheme.onSurfaceVariant;
    final (String? headline, Color headColor) = switch (runState) {
      DashboardRunState.running || DashboardRunState.suspended => (
        ipInfo != null
            ? regionNameOf(
                ipInfo.countryCode,
                Localizations.maybeLocaleOf(context),
              )
            : failed
            ? appLocalizations.serviceFailed
            : null,
        runState == DashboardRunState.suspended || failed
            ? mute
            : colorScheme.onSurface,
      ),
      DashboardRunState.stopped => (appLocalizations.notConnected, mute),
      DashboardRunState.connecting => (appLocalizations.connecting, mute),
      DashboardRunState.coreFailed => (
        appLocalizations.coreFailed,
        DashboardColors.of(context).stop,
      ),
      DashboardRunState.noProfile => (appLocalizations.noProfileTitle, mute),
    };
    final Widget sub = switch (runState) {
      DashboardRunState.running when failed => DashboardLink(
        label: appLocalizations.retry,
        onTap: () => _refresh(null),
      ),
      DashboardRunState.running when group != null && node != null =>
        _RouteLine(group: group, node: node),
      DashboardRunState.running => const SizedBox.shrink(),
      DashboardRunState.suspended => _SubText(appLocalizations.networkPaused),
      DashboardRunState.stopped => _SubText(
        appLocalizations.trafficDirect,
        color: mute,
      ),
      DashboardRunState.connecting => _SubText(
        appLocalizations.startingCore,
        color: mute,
      ),
      DashboardRunState.coreFailed => _SubText(
        ref.watch(coreErrorMessageProvider) ?? appLocalizations.coreFailedDesc,
        maxLines: null,
      ),
      DashboardRunState.noProfile => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        children: [
          _SubText(appLocalizations.noProfileDesc),
          DashboardLink(
            label: appLocalizations.addProfile,
            onTap: () => showProfilesSheet(context),
          ),
        ],
      ),
    };
    final ipValue = ipInfo == null
        ? null
        : ref.watch(appSettingProvider.select((state) => state.hideIp))
        ? _ipMask
        : ipInfo.ip;
    final risky = quality?.level == IpQualityLevel.risky;
    final organization = switch (quality) {
      IpQuality(organization: final name?) when name.isNotEmpty => name,
      IpQuality(asn: final asn?) => 'AS$asn',
      _ => null,
    };
    Widget fact(String? value, {Color? color, bool loading = false}) =>
        value != null
        ? DashboardFactText(value, color: color)
        : loading
        ? const _FactPlaceholder()
        : const DashboardFactText('—');
    final ipFact = DashboardFact(
      label: appLocalizations.outboundIp,
      value: ipValue == null
          ? fact(null, loading: active && !failed)
          : _Tappable(
              tooltip: appLocalizations.details(appLocalizations.outboundIp),
              onTap: () => showIpQualitySheet(context, ip: ipInfo!.ip),
              child: DashboardFactText(ipValue),
            ),
    );
    final qualityFact = DashboardFact(
      label: appLocalizations.ipQualityShort,
      value: fact(
        quality == null
            ? null
            : density.isDesktop
            ? '${quality.level.label(context)} · ${quality.type.label(context)}'
            : quality.level.label(context),
        color: risky ? DashboardColors.of(context).stop : null,
        loading: qualityLoading,
      ),
    );
    if (!density.isDesktop) {
      return DashboardCard(
        semanticLabel: appLocalizations.exitRegion,
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appLocalizations.exitRegion,
              style: DashboardText.label(context),
            ),
            const SizedBox(height: 4),
            _Headline(
              text: headline,
              color: headColor,
              maxSize: 40,
              minSize: 32,
              width: grid.content,
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: sub,
              ),
            ),
            const SizedBox(height: 8),
            _FactRow(
              widths: [grid.span(2), grid.column, grid.column],
              gap: grid.gutter,
              children: [
                ipFact,
                qualityFact,
                DashboardFact(
                  label: appLocalizations.runTime,
                  value: active ? const _RunTime() : fact(null),
                ),
              ],
            ),
          ],
        ),
      );
    }
    final block = math.max(112.0, grid.span(2));
    final width = grid.content - block - grid.gutter;
    return DashboardCard(
      semanticLabel: appLocalizations.exitRegion,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: grid.gutter,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (active) const ProfileExpiryNotice(),
                      Text(
                        appLocalizations.exitRegion,
                        style: DashboardText.label(context),
                      ),
                      const SizedBox(height: 4),
                      _Headline(
                        text: headline,
                        color: headColor,
                        maxSize: density.isCompact ? 56 : 72,
                        minSize: 48,
                        width: width,
                      ),
                      const SizedBox(height: 8),
                      sub,
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: _FactRow(
                      widths: [for (var i = 0; i < 3; i++) grid.span(3)],
                      gap: grid.gutter,
                      children: [
                        ipFact,
                        qualityFact,
                        DashboardFact(
                          label: appLocalizations.ipOrganization,
                          value: fact(organization, loading: qualityLoading),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: DashboardStartButton.square(size: block),
            ),
          ],
        ),
      ),
    );
  }
}

/// The region set as large as its column lets it, down to [minSize], and
/// past that over two lines.
class _Headline extends StatelessWidget {
  const _Headline({
    required this.text,
    required this.color,
    required this.maxSize,
    required this.minSize,
    required this.width,
  });

  final String? text;
  final Color color;
  final double maxSize;
  final double minSize;
  final double width;

  @override
  Widget build(BuildContext context) {
    final text = this.text;
    final largest = DashboardText.headline(context, maxSize, color: color);
    if (text == null) {
      return SkeletonText(width: maxSize * 3, style: largest);
    }
    final natural = globalState.measure
        .computeTextSize(Text(text, style: largest))
        .width;
    final size = natural <= width
        ? maxSize
        : math.max(minSize, (maxSize * width / natural).floorToDouble());
    return Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: DashboardText.headline(context, size, color: color),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow({
    required this.widths,
    required this.gap,
    required this.children,
  });

  final List<double> widths;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: gap,
      children: [
        for (final (index, child) in children.indexed)
          if (index < children.length - 1)
            SizedBox(width: widths[index], child: child)
          else
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: widths[index]),
                child: child,
              ),
            ),
      ],
    );
  }
}

class _FactPlaceholder extends StatelessWidget {
  const _FactPlaceholder();

  @override
  Widget build(BuildContext context) {
    final style = DashboardText.value(context);
    return SizedBox(
      width: 72,
      height: style.fontSize! * style.height!,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: SizedBox(
          width: 72,
          height: style.fontSize! * 0.8,
          child: ColoredBox(color: DashboardColors.of(context).faint),
        ),
      ),
    );
  }
}

class _SubText extends StatelessWidget {
  const _SubText(this.text, {this.color, this.maxLines = 2});

  final String text;
  final Color? color;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: maxLines,
      overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
      style: DashboardText.lead(context).copyWith(color: color),
    );
  }
}

class _Tappable extends StatelessWidget {
  const _Tappable({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: FocusRing(
        shape: AppShape.none,
        child: InkWell(customBorder: AppShape.none, onTap: onTap, child: child),
      ),
    );
  }
}

/// The group the traffic takes and the node it goes out by, with a link to
/// the proxies to pick another.
class _RouteLine extends ConsumerWidget {
  const _RouteLine({required this.group, required this.node});

  final String group;
  final String node;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = !DashboardDensityScope.of(context).isDesktop;
    final colorScheme = context.colorScheme;
    final style = mobile
        ? DashboardText.body(context)
        : DashboardText.lead(context);
    final route = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$group → ',
            style: style.copyWith(color: colorScheme.onSurfaceVariant),
          ),
          TextSpan(
            text: node,
            style: mobile
                ? DashboardText.value(context)
                : DashboardText.lead(context, emphasized: true),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final link = DashboardLink(
      label: mobile
          ? context.appLocalizations.switchNodeShort
          : context.appLocalizations.switchNode,
      style: mobile ? DashboardText.smallLink(context) : null,
      onTap: () =>
          ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.proxies),
    );
    return Row(
      mainAxisSize: mobile ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: mobile ? 12 : 16,
      children: [
        if (mobile) Expanded(child: route) else Flexible(child: route),
        link,
      ],
    );
  }
}

class _RunTime extends ConsumerWidget {
  const _RunTime();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DashboardFactText(getTimeText(ref.watch(runTimeProvider)));
  }
}

const _stateDuration = Duration(milliseconds: 150);

enum _StartKind { stop, start, wait, retry, unavailable }

class DashboardStartButton extends ConsumerStatefulWidget {
  const DashboardStartButton.square({super.key, required this.size});

  final double size;

  @override
  ConsumerState<DashboardStartButton> createState() =>
      _DashboardStartButtonState();
}

class _DashboardStartButtonState extends ConsumerState<DashboardStartButton> {
  var _hovered = false;
  var _focused = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final appLocalizations = context.appLocalizations;
    final density = DashboardDensityScope.of(context);
    final runState = watchRunState(ref);
    final kind = switch (runState) {
      DashboardRunState.running ||
      DashboardRunState.suspended => _StartKind.stop,
      DashboardRunState.stopped => _StartKind.start,
      DashboardRunState.connecting => _StartKind.wait,
      DashboardRunState.coreFailed => _StartKind.retry,
      DashboardRunState.noProfile => _StartKind.unavailable,
    };
    final ink = colorScheme.onSurface;
    final (Color fill, Color foreground, Color? edge) = switch (kind) {
      _StartKind.stop => (colors.stop, colors.onStop, null),
      _StartKind.start || _StartKind.retry => (ink, colors.page, null),
      _StartKind.wait => (Colors.transparent, ink, ink),
      _StartKind.unavailable => (
        colors.faint,
        colorScheme.onSurfaceVariant,
        null,
      ),
    };
    final enabled = kind != _StartKind.wait && kind != _StartKind.unavailable;
    final action = switch (kind) {
      _StartKind.stop => appLocalizations.stop,
      _StartKind.start || _StartKind.unavailable => appLocalizations.start,
      _StartKind.wait => appLocalizations.waitAction,
      _StartKind.retry => appLocalizations.retry,
    };
    final state = switch (runState) {
      DashboardRunState.running => appLocalizations.running,
      DashboardRunState.suspended => appLocalizations.suspended,
      DashboardRunState.connecting => appLocalizations.connecting,
      DashboardRunState.coreFailed => appLocalizations.coreFailed,
      DashboardRunState.stopped ||
      DashboardRunState.noProfile => appLocalizations.notRunning,
    };
    void press() {
      if (kind == _StartKind.retry) {
        restartCoreWithConfirm(context, ref);
      } else {
        ref.read(commonActionProvider.notifier).toggleRunning();
      }
    }

    final wordSize = dashboardSizeOf(
      density,
      wide: 32,
      compact: 28,
      mobile: 24,
    );
    final word = Text(
      action,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DashboardText.figure(context, wordSize, color: foreground),
    );
    final icon = _StartIcon(kind: kind, size: 24, color: foreground);
    final overlay = enabled && (_hovered || _focused) ? 0.06 : 0.0;
    final size = widget.size;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$state, $action',
      child: InkResponse(
        onTap: enabled ? press : null,
        onHover: (value) => setState(() => _hovered = value),
        onFocusChange: (value) => setState(() => _focused = value),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        splashFactory: NoSplash.splashFactory,
        child: ExcludeSemantics(
          child: SizedBox.square(
            dimension: size,
            child: AnimatedContainer(
              duration: context.motionDuration(_stateDuration),
              padding: EdgeInsets.all(
                size >= 160
                    ? 16
                    : density.isDesktop
                    ? 12
                    : 10,
              ),
              decoration: ShapeDecoration(
                color: Color.alphaBlend(
                  foreground.withValues(alpha: overlay),
                  fill,
                ),
                shape: AppShape.none.copyWith(
                  side: _focused
                      ? focusRingSide(colorScheme, standsOff: true)
                      : edge != null
                      ? BorderSide(color: edge, width: 2)
                      : BorderSide.none,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [icon, word],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StartIcon extends StatelessWidget {
  const _StartIcon({
    required this.kind,
    required this.size,
    required this.color,
  });

  final _StartKind kind;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (kind == _StartKind.retry) {
      return GlyphIcon(AppGlyphs.refresh, size: size, color: color);
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _StartIconPainter(kind: kind, color: color),
      ),
    );
  }
}

class _StartIconPainter extends CustomPainter {
  const _StartIconPainter({required this.kind, required this.color});

  final _StartKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final unit = size.width / 24;
    switch (kind) {
      case _StartKind.stop:
        canvas.drawRect(const Rect.fromLTWH(3, 3, 18, 18).scale(unit), paint);
      case _StartKind.start || _StartKind.unavailable:
        canvas.drawPath(
          Path()
            ..moveTo(4 * unit, 2 * unit)
            ..lineTo(22 * unit, 12 * unit)
            ..lineTo(4 * unit, 22 * unit)
            ..close(),
          paint,
        );
      case _StartKind.wait:
        for (final x in const [2.0, 10.0, 18.0]) {
          canvas.drawRect(Rect.fromLTWH(x, 10, 4, 4).scale(unit), paint);
        }
      case _StartKind.retry:
        break;
    }
  }

  @override
  bool shouldRepaint(_StartIconPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}

extension on Rect {
  Rect scale(double factor) => Rect.fromLTWH(
    left * factor,
    top * factor,
    width * factor,
    height * factor,
  );
}
