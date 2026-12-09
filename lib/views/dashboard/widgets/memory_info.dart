import 'dart:io';
import 'dart:math';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/method.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/core.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'card.dart';

@immutable
class MemorySnapshot {
  const MemorySnapshot({
    this.app = 0,
    this.coreTotal = 0,
    this.core,
    this.coreInProcess = false,
  });

  final int app;
  final int coreTotal;
  final CoreMemoryStats? core;
  final bool coreInProcess;

  int get total => app + coreTotal;

  int get coreOther => max(0, coreTotal - (core?.runtimeTotal ?? 0));

  /// On Android the Core shares the app process, so its runtime accounting is
  /// carved out of the process RSS instead of added on top of it.
  static MemorySnapshot resolve({
    required int rss,
    required CoreMemoryStats? core,
    required bool coreInProcess,
  }) {
    if (core == null) {
      return MemorySnapshot(app: rss, coreInProcess: coreInProcess);
    }
    if (coreInProcess) {
      final runtime = core.runtimeTotal;
      return MemorySnapshot(
        app: max(0, rss - runtime),
        coreTotal: runtime,
        core: core,
        coreInProcess: true,
      );
    }
    return MemorySnapshot(app: rss, coreTotal: core.rss, core: core);
  }
}

typedef MemoryReader = Future<MemorySnapshot> Function();

Future<MemorySnapshot?> _readMemory(WidgetRef ref, MemoryReader? reader) async {
  try {
    return reader != null ? await reader() : await _readSnapshot(ref);
  } catch (error) {
    commonPrint.log(
      'updateMemory error: $error',
      logLevel: coreFailureLogLevel(error),
    );
    return null;
  }
}

Future<MemorySnapshot> _readSnapshot(WidgetRef ref) async {
  final rss = ProcessInfo.currentRss;
  final coreConnected = ref.read(coreStatusProvider) == CoreStatus.connected;
  final core = coreConnected
      ? await ref.read(coreHandlerProvider).getMemoryStats()
      : null;
  return MemorySnapshot.resolve(
    rss: rss,
    core: core,
    coreInProcess: system.isAndroid,
  );
}

class MemoryInfo extends ConsumerStatefulWidget {
  final MemoryReader? memoryReader;

  /// One row of the desktop's device module rather than a module of its own.
  final bool asRow;

  const MemoryInfo({
    super.key,
    this.asRow = false,
    @visibleForTesting this.memoryReader,
  });

  @override
  ConsumerState<MemoryInfo> createState() => _MemoryInfoState();
}

class _MemoryInfoState extends ConsumerState<MemoryInfo>
    with WidgetsBindingObserver, ActivePollingMixin<MemoryInfo> {
  final _memoryStateNotifier = ValueNotifier<MemorySnapshot>(
    const MemorySnapshot(),
  );
  var _detailOpen = false;

  @override
  Duration get pollInterval => const Duration(seconds: 2);

  @override
  bool get canPoll => super.canPoll && !_detailOpen;

  @override
  void dispose() {
    _memoryStateNotifier.dispose();
    super.dispose();
  }

  @override
  Future<void> poll(PollGuard isCurrent) async {
    final memory = await _readMemory(ref, widget.memoryReader);
    if (memory == null || !isCurrent()) {
      return;
    }
    _memoryStateNotifier.value = memory;
  }

  // The sheet outlives the card when a resize swaps the dashboard layout, so it
  // reads on its own and the card rests until it closes.
  Future<void> _showDetail() async {
    if (_detailOpen) {
      return;
    }
    _detailOpen = true;
    stopPolling();
    await showSheet(
      context: context,
      builder: (_) => MemoryDetailSheet(
        initial: _memoryStateNotifier.value,
        memoryReader: widget.memoryReader,
      ),
    );
    if (!mounted) {
      return;
    }
    _detailOpen = false;
    restartPolling();
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    if (widget.asRow) {
      return ValueListenableBuilder(
        valueListenable: _memoryStateNotifier,
        builder: (_, memory, _) => DashboardDetailRow(
          label: appLocalizations.memoryShort,
          value: dashboardTraffic(memory.total),
          tooltip: appLocalizations.details(appLocalizations.memoryInfo),
          onTap: _showDetail,
        ),
      );
    }
    return DashboardCard(
      semanticLabel: appLocalizations.memoryInfo,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardCardHeader(
            title: appLocalizations.memoryInfo,
            onTap: _showDetail,
          ),
          ValueListenableBuilder(
            valueListenable: _memoryStateNotifier,
            builder: (_, memory, _) => _MemorySummary(memory: memory),
          ),
        ],
      ),
    );
  }
}

class _MemorySummary extends StatelessWidget {
  const _MemorySummary({required this.memory});

  final MemorySnapshot memory;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final total = memory.total.traffic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        DashboardFigure(value: total.value, unit: total.unit, size: 24),
        Text(
          '${appLocalizations.app} ${dashboardTraffic(memory.app)}'
          ' · ${appLocalizations.core} ${dashboardTraffic(memory.coreTotal)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashboardText.label(context),
        ),
      ],
    );
  }
}

class MemoryDetailSheet extends ConsumerStatefulWidget {
  const MemoryDetailSheet({
    super.key,
    required this.initial,
    @visibleForTesting this.memoryReader,
  });

  final MemorySnapshot initial;
  final MemoryReader? memoryReader;

  @override
  ConsumerState<MemoryDetailSheet> createState() => _MemoryDetailSheetState();
}

class _MemoryDetailSheetState extends ConsumerState<MemoryDetailSheet>
    with WidgetsBindingObserver, ActivePollingMixin<MemoryDetailSheet> {
  static const _minReleaseFeedback = Duration(milliseconds: 500);

  late MemorySnapshot _snapshot = widget.initial;
  bool _isReleasing = false;

  @override
  Duration get pollInterval => const Duration(seconds: 2);

  @override
  Future<void> poll(PollGuard isCurrent) async {
    final memory = await _readMemory(ref, widget.memoryReader);
    if (memory == null || !isCurrent()) {
      return;
    }
    setState(() => _snapshot = memory);
  }

  /// Resolves to the bytes freed.
  Future<int> _release() async {
    final before = _snapshot.total;
    await ref.read(coreHandlerProvider).requestGc();
    if (!mounted) {
      return 0;
    }
    final memory = await _readMemory(ref, widget.memoryReader);
    if (memory == null || !mounted) {
      return 0;
    }
    setState(() => _snapshot = memory);
    return max(0, before - memory.total);
  }

  Future<void> _handleRelease() async {
    if (_isReleasing) {
      return;
    }
    setState(() => _isReleasing = true);
    final appLocalizations = context.appLocalizations;
    String message;
    var level = MessageLevel.success;
    try {
      final (freed, _) = await (
        _release(),
        Future<void>.delayed(_minReleaseFeedback),
      ).wait;
      message = freed > 0
          ? appLocalizations.memoryReleasedSize(freed.traffic.show)
          : appLocalizations.memoryReleased;
    } catch (error) {
      commonPrint.log(
        'releaseMemory error: $error',
        logLevel: coreFailureLogLevel(error),
      );
      message = appLocalizations.releaseMemoryFailed;
      level = MessageLevel.error;
    }
    if (!mounted) {
      return;
    }
    setState(() => _isReleasing = false);
    context.showNotifier(message, level: level);
  }

  List<Widget> _appItems(
    AppLocalizations appLocalizations,
    MemorySnapshot snapshot,
  ) {
    return [
      _MemoryRow(
        label: appLocalizations.memoryAppResident,
        bytes: snapshot.app,
        total: snapshot.app,
      ),
    ];
  }

  List<Widget> _coreItems(
    AppLocalizations appLocalizations,
    MemorySnapshot snapshot,
  ) {
    final core = snapshot.core;
    if (core == null) {
      return [ListItem(title: Text(appLocalizations.memoryCoreNotRunning))];
    }
    final total = snapshot.coreTotal;
    return [
      _MemoryRow(
        label: appLocalizations.memoryCoreHeapInuse,
        bytes: core.heapInuse,
        total: total,
      ),
      _MemoryRow(
        label: appLocalizations.memoryCoreHeapIdle,
        bytes: core.heapIdle,
        total: total,
      ),
      _MemoryRow(
        label: appLocalizations.memoryCoreStack,
        bytes: core.stackInuse,
        total: total,
      ),
      _MemoryRow(
        label: appLocalizations.memoryCoreRuntime,
        bytes: core.runtimeOther,
        total: total,
      ),
      if (snapshot.coreOther > 0)
        _MemoryRow(
          label: appLocalizations.other,
          bytes: snapshot.coreOther,
          total: total,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    return CommonScaffold(
      title: appLocalizations.memoryInfo,
      actions: [
        AppBarActionButton(
          data: IconButtonData(
            glyph: AppGlyphs.broom,
            tooltip: appLocalizations.releaseMemory,
            isLoading: _isReleasing,
            onPressed: _handleRelease,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16).copyWith(
          top: context.contentTopPadding,
          bottom: 20 + context.bottomInset,
        ),
        children: [
          _MemoryOverview(snapshot: _snapshot),
          _MemorySection(
            title: _snapshot.coreInProcess
                ? appLocalizations.memoryAppShared
                : appLocalizations.app,
            bytes: _snapshot.app,
            items: _appItems(appLocalizations, _snapshot),
          ),
          _MemorySection(
            title: appLocalizations.core,
            bytes: _snapshot.coreTotal,
            contentKey: ValueKey(_snapshot.core != null),
            items: _coreItems(appLocalizations, _snapshot),
          ),
        ],
      ),
    );
  }
}

class _MemorySection extends StatelessWidget {
  const _MemorySection({
    required this.title,
    required this.bytes,
    required this.items,
    this.contentKey,
  });

  final String title;
  final int bytes;
  final List<Widget> items;

  /// A change cross-fades the rows instead of swapping them in place.
  final Key? contentKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListHeader(
          title: title,
          trailing: Text(
            bytes.traffic.show,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ),
        AnimatedSize(
          alignment: Alignment.topCenter,
          duration: context.motionDuration(commonDuration),
          curve: Easing.standard,
          child: FadeThroughBox(
            alignment: Alignment.topCenter,
            child: KeyedSubtree(key: contentKey, child: generateGroup(items)),
          ),
        ),
      ],
    );
  }
}

class _MemoryOverview extends StatelessWidget {
  const _MemoryOverview({required this.snapshot});

  /// The optical edge of the xl-radius cards, not their geometric one.
  static const _inset = 5.0;

  final MemorySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colorScheme = context.colorScheme;
    final total = snapshot.total.traffic;
    return Padding(
      padding: const EdgeInsets.fromLTRB(_inset, 8, _inset, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            appLocalizations.total,
            style: AppTextStyle.headline
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                total.value,
                style: AppTextStyle.title1
                    .of(context, emphasized: true)
                    .copyWith(color: colorScheme.onSurface),
              ),
              const SizedBox(width: 6),
              Text(
                total.unit,
                style: AppTextStyle.headline
                    .of(context)
                    .copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _MemoryBar(
            segments: [
              (bytes: snapshot.app, color: colorScheme.primary),
              (
                bytes: snapshot.coreTotal,
                color: context.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            snapshot.coreInProcess
                ? appLocalizations.memoryEstimateSharedDesc
                : appLocalizations.memoryEstimateDesc,
            style: AppTextStyle.footnote
                .of(context)
                .copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _MemoryBar extends StatelessWidget {
  const _MemoryBar({required this.segments});

  static const _gap = 2.0;

  final List<({int bytes, Color color})> segments;

  @override
  Widget build(BuildContext context) {
    final duration = context.motionDuration(commonDuration);
    final total = segments.fold(
      0,
      (sum, segment) => sum + max(0, segment.bytes),
    );
    return ClipRSuperellipse(
      borderRadius: AppRadius.full,
      child: SizedBox(
        height: 8,
        child: total == 0
            ? ColoredBox(color: DashboardColors.of(context).line)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, segment) in segments.indexed) ...[
                    if (index > 0)
                      AnimatedContainer(
                        duration: duration,
                        curve: Easing.standard,
                        width:
                            segment.bytes > 0 &&
                                segments
                                    .take(index)
                                    .any((previous) => previous.bytes > 0)
                            ? _gap
                            : 0,
                      ),
                    // Whole percents, so the drift between two polls does not
                    // replay the animation every time.
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        end: (max(0, segment.bytes) * 100 / total)
                            .roundToDouble(),
                      ),
                      duration: duration,
                      curve: Easing.standard,
                      builder: (_, percent, child) => Expanded(
                        flex: (percent * 100).round(),
                        child: child!,
                      ),
                      child: ColoredBox(color: segment.color),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _MemoryRow extends StatelessWidget {
  const _MemoryRow({
    required this.label,
    required this.bytes,
    required this.total,
  });

  final String label;
  final int bytes;
  final int total;

  @override
  Widget build(BuildContext context) {
    final percent = total == 0 ? 0 : bytes * 100 / total;
    return ListItem(
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 20,
        children: [
          Flexible(child: Text(label)),
          Text(
            '${percent.fixed(decimals: 1)}%',
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
