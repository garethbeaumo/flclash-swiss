import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';

enum TakeoverSwitch { systemProxy, tun }

String _titleOf(BuildContext context, TakeoverSwitch kind) => switch (kind) {
  TakeoverSwitch.systemProxy => context.appLocalizations.systemProxy,
  TakeoverSwitch.tun => context.appLocalizations.tun,
};

(bool, ValueChanged<bool>) _watchTakeover(WidgetRef ref, TakeoverSwitch kind) =>
    switch (kind) {
      TakeoverSwitch.systemProxy => (
        ref.watch(networkSettingProvider.select((state) => state.systemProxy)),
        (value) => ref
            .read(networkSettingProvider.notifier)
            .update((state) => state.copyWith(systemProxy: value)),
      ),
      TakeoverSwitch.tun => (
        ref.watch(patchClashConfigProvider.select((state) => state.tun.enable)),
        (value) => ref
            .read(patchClashConfigProvider.notifier)
            .update((state) => state.copyWith.tun(enable: value)),
      ),
    };

String _stateOf(BuildContext context, bool value) => value
    ? context.appLocalizations.switchOn
    : context.appLocalizations.switchOff;

/// Each switch and its state on one line, as the dashboard editor sums the
/// module up.
String networkTakeoverSummary(BuildContext context, WidgetRef ref) => [
  for (final kind in TakeoverSwitch.values)
    '${_titleOf(context, kind)} ${_stateOf(context, _watchTakeover(ref, kind).$1)}',
].join(' · ');

String vpnSummary(BuildContext context, WidgetRef ref) => _stateOf(
  context,
  ref.watch(vpnSettingProvider.select((state) => state.enable)),
);

/// Both switches in one module, for a desktop platform in a phone-wide window.
class NetworkTakeoverCard extends ConsumerWidget {
  const NetworkTakeoverCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    return DashboardCard(
      semanticLabel: appLocalizations.networkTakeover,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(title: appLocalizations.networkTakeover),
          for (final kind in TakeoverSwitch.values)
            if (_watchTakeover(ref, kind) case (final value, final change))
              DashboardSwitchRow(
                title: _titleOf(context, kind),
                value: value,
                onChanged: change,
              ),
        ],
      ),
    );
  }
}

/// One switch under its name, a quarter of the desktop's routing row.
class NetworkTakeoverTile extends ConsumerWidget {
  const NetworkTakeoverTile(this.kind, {super.key});

  final TakeoverSwitch kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (value, change) = _watchTakeover(ref, kind);
    return _SwitchTile(
      title: _titleOf(context, kind),
      value: value,
      onChanged: change,
    );
  }
}

void _setVpn(WidgetRef ref, bool value) => ref
    .read(vpnSettingProvider.notifier)
    .update((state) => state.copyWith(enable: value));

/// The VPN switch in the routing row, in place of the takeover switches.
class VpnTile extends ConsumerWidget {
  const VpnTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      vpnSettingProvider.select((state) => state.enable),
    );
    return _SwitchTile(
      title: 'VPN',
      value: enabled,
      onChanged: (value) => _setVpn(ref, value),
    );
  }
}

class VpnCard extends ConsumerWidget {
  const VpnCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      vpnSettingProvider.select((state) => state.enable),
    );
    return DashboardCard(
      semanticLabel: 'VPN',
      child: DashboardSwitchRow(
        title: 'VPN',
        value: enabled,
        onChanged: (value) => _setVpn(ref, value),
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return DashboardCard(
      semanticLabel: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashboardText.label(context),
          ),
          DashboardSwitch(
            value: value,
            onChanged: onChanged,
            semanticLabel: title,
          ),
        ],
      ),
    );
  }
}
