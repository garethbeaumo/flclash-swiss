import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'memory_info.dart';

Future<void> copyToClipboard(BuildContext context, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    context.showNotifier(
      context.appLocalizations.copySuccess,
      level: MessageLevel.success,
    );
  }
}

String? _addressOf(String? localIp, bool allowLan, int port) =>
    localIp == null || localIp.isEmpty
    ? null
    : allowLan
    ? '$localIp:$port'
    : localIp;

void _setAllowLan(WidgetRef ref, bool value) => ref
    .read(patchClashConfigProvider.notifier)
    .update((state) => state.copyWith(allowLan: value));

/// The phone's module: the address the LAN reaches this device at, a tap
/// copying it, over the switch that opens the proxy to the LAN.
class IntranetIpCard extends ConsumerWidget {
  const IntranetIpCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final localIp = ref.watch(localIpProvider);
    final allowLan = ref.watch(
      patchClashConfigProvider.select((state) => state.allowLan),
    );
    final port = ref.watch(
      patchClashConfigProvider.select((state) => state.mixedPort),
    );
    final address = _addressOf(localIp, allowLan, port);
    final style = DashboardText.figure(context, 24);
    return DashboardCard(
      semanticLabel: appLocalizations.intranetIP,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: appLocalizations.intranetIP,
            onTap: address == null
                ? null
                : () => copyToClipboard(context, address),
          ),
          switch (localIp) {
            null => SkeletonText(width: 120, style: style),
            '' => Text(
              appLocalizations.noNetwork,
              maxLines: 1,
              style: style.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
            final ip => DashboardFitText(ip, style: style),
          },
          const SizedBox(height: 4),
          DashboardSwitchRow(
            title: appLocalizations.allowLan,
            value: allowLan,
            onChanged: (value) => _setAllowLan(ref, value),
          ),
        ],
      ),
    );
  }
}

/// This device on desktop, a quarter wide: its LAN address, the switch that
/// opens the proxy to the LAN, and the memory the app and Core hold.
class DeviceCard extends ConsumerWidget {
  const DeviceCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final localIp = ref.watch(localIpProvider);
    final allowLan = ref.watch(
      patchClashConfigProvider.select((state) => state.allowLan),
    );
    final port = ref.watch(
      patchClashConfigProvider.select((state) => state.mixedPort),
    );
    final address = _addressOf(localIp, allowLan, port);
    return DashboardCard(
      semanticLabel: appLocalizations.thisDevice,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          DashboardCardHeader(title: appLocalizations.thisDevice),
          DashboardDetailRow(
            label: appLocalizations.intranetIP,
            value: switch (localIp) {
              null => '…',
              '' => appLocalizations.noNetwork,
              final ip => ip,
            },
            tooltip: appLocalizations.copy,
            onTap: address == null
                ? null
                : () => copyToClipboard(context, address),
          ),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  appLocalizations.allowLan,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashboardText.muted(context),
                ),
              ),
              DashboardSwitch(
                value: allowLan,
                onChanged: (value) => _setAllowLan(ref, value),
                semanticLabel: appLocalizations.allowLan,
              ),
            ],
          ),
          const MemoryInfo(asRow: true),
        ],
      ),
    );
  }
}
