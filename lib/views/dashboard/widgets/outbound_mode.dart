import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';

void _changeMode(WidgetRef ref, Mode mode) {
  if (ref.read(patchClashConfigProvider).mode == mode) return;
  ref.read(setupActionProvider.notifier).changeMode(mode);
}

class OutboundModeCard extends ConsumerWidget {
  const OutboundModeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    final title = context.appLocalizations.outboundMode;
    final grid = DashboardDensityScope.gridOf(context);
    final control = DashboardSegmented<Mode>(
      values: Mode.values,
      selected: mode,
      labelOf: (mode) => mode.label,
      onSelected: (mode) => _changeMode(ref, mode),
      height: DashboardDensityScope.of(context).isDesktop ? 52 : 48,
    );
    if (DashboardDensityScope.of(context).isDesktop) {
      return DashboardCard(
        semanticLabel: title,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text(title, style: DashboardText.label(context)),
            control,
          ],
        ),
      );
    }
    return DashboardCard(
      semanticLabel: title,
      child: Row(
        spacing: grid.gutter,
        children: [
          SizedBox(
            width: grid.column,
            child: Text(
              title,
              maxLines: 2,
              style: DashboardText.label(context),
            ),
          ),
          Expanded(child: control),
        ],
      ),
    );
  }
}
