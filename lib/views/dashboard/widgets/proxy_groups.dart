import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/proxies/proxies.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';

/// The proxies page stays mounted under the dashboard and filters by the same
/// query, so the sheet searches on its own and hands the page's query back.
Future<void> showProxiesSheet(BuildContext context, {String? groupName}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  if (groupName != null) {
    container
        .read(proxiesActionProvider.notifier)
        .updateCurrentGroupName(groupName);
  }
  final query = queryProvider(QueryTag.proxies);
  final pageQuery = container.read(query);
  container.read(query.notifier).value = '';
  await showSheet<void>(
    context: context,
    builder: (_) => const ProxiesView(picker: true),
  );
  container.read(query.notifier).value = pageQuery;
}

/// The first groups by name in one column and the node each goes out by in
/// the next, so the nodes line up with the grid; the header opens them all.
class ProxyGroupsCard extends ConsumerWidget {
  const ProxyGroupsCard({super.key});

  static const _shownRows = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final groups = ref.watch(visibleGroupsStateProvider).value;
    final grid = DashboardDensityScope.gridOf(context);
    final desktop = DashboardDensityScope.of(context).isDesktop;
    return DashboardCard(
      semanticLabel: appLocalizations.proxyGroup,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          DashboardCardHeader(
            title: groups.isEmpty
                ? appLocalizations.proxyGroup
                : '${appLocalizations.proxyGroup} · ${groups.length}',
            onTap: groups.isEmpty ? null : () => showProxiesSheet(context),
          ),
          if (groups.isEmpty)
            const _GroupsEmpty()
          else
            for (final group in groups.take(_shownRows))
              _GroupRow(group: group, gap: grid.gutter, showDelay: desktop),
        ],
      ),
    );
  }
}

class _GroupRow extends ConsumerWidget {
  const _GroupRow({
    required this.group,
    required this.gap,
    required this.showDelay,
  });

  final Group group;
  final double gap;
  final bool showDelay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final node = ref.watch(selectedProxyNameProvider(group.name)) ?? '';
    final delay = showDelay
        ? ref.watch(
            delayProvider(proxyName: group.name, testUrl: group.testUrl),
          )
        : null;
    final muted = DashboardText.muted(context);
    return Semantics(
      button: true,
      label: '${group.name}, ${node.isEmpty ? '—' : node}',
      excludeSemantics: true,
      onTap: () => showProxiesSheet(context, groupName: group.name),
      child: FocusRing(
        shape: AppShape.none,
        child: InkWell(
          customBorder: AppShape.none,
          onTap: () => showProxiesSheet(context, groupName: group.name),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              spacing: gap,
              children: [
                Expanded(
                  child: EmojiText(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: DashboardText.value(context),
                  ),
                ),
                Expanded(
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: EmojiText(
                          node.isEmpty ? '—' : node,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: showDelay
                              ? DashboardText.body(context)
                              : muted,
                        ),
                      ),
                      if (delay != null)
                        Text(
                          delay < 0 ? appLocalizations.timeout : '$delay ms',
                          maxLines: 1,
                          style: delay < 0
                              ? muted.copyWith(
                                  color: DashboardColors.of(context).stop,
                                )
                              : muted,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupsEmpty extends ConsumerWidget {
  const _GroupsEmpty();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final connected = ref.watch(coreStatusProvider) == CoreStatus.connected;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            connected
                ? appLocalizations.nullTip(appLocalizations.proxyGroup)
                : appLocalizations.memoryCoreNotRunning,
            style: DashboardText.value(context),
          ),
          if (!connected)
            Text(
              appLocalizations.proxyGroupsAfterStart,
              style: DashboardText.label(context),
            ),
        ],
      ),
    );
  }
}
