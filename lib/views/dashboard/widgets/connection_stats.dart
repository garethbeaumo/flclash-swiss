import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'feed.dart';

class ConnectionStatsCard extends ConsumerStatefulWidget {
  const ConnectionStatsCard({super.key});

  @override
  ConsumerState<ConnectionStatsCard> createState() =>
      _ConnectionStatsCardState();
}

class _ConnectionStatsCardState extends ConsumerState<ConnectionStatsCard>
    with
        WidgetsBindingObserver,
        ActivePollingMixin<ConnectionStatsCard>,
        ConnectionsPolling<ConnectionStatsCard> {
  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final density = DashboardDensityScope.of(context);
    return DashboardCard(
      semanticLabel: appLocalizations.connections,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: appLocalizations.connections,
            onTap: () => openDashboardFeed(context, DashboardFeed.connections),
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder(
            valueListenable: connectionCount,
            builder: (context, count, _) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: DashboardFigure(
                value: dashboardCount(count),
                unit: appLocalizations.activeConnections,
                size: dashboardSizeOf(
                  density,
                  wide: 32,
                  compact: 28,
                  mobile: 24,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ThrottledCount(
            provider: requestCountProvider,
            builder: (_, requests) => ThrottledCount(
              provider: dnsQueryCountProvider,
              builder: (context, dns) => Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  _FeedCount(
                    feed: DashboardFeed.requests,
                    label: appLocalizations.requests,
                    text: appLocalizations.requestCountShort(
                      dashboardCount(requests),
                    ),
                  ),
                  Text('·', style: DashboardText.label(context)),
                  _FeedCount(
                    feed: DashboardFeed.dns,
                    label: appLocalizations.dnsQueries,
                    text: appLocalizations.dnsCountShort(dashboardCount(dns)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedCount extends StatelessWidget {
  const _FeedCount({
    required this.feed,
    required this.label,
    required this.text,
  });

  final DashboardFeed feed;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    void open() => openDashboardFeed(context, feed);
    return Semantics(
      button: true,
      label: label,
      value: text,
      onTap: open,
      excludeSemantics: true,
      child: FocusRing(
        shape: AppShape.none,
        standsOff: true,
        child: InkWell(
          customBorder: AppShape.none,
          onTap: open,
          child: Text(text, style: DashboardText.label(context)),
        ),
      ),
    );
  }
}
