import 'dart:ui' show lerpDouble;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'style.dart';
import 'widget_registry.dart';
import 'widgets/feed.dart';
import 'widgets/network_takeover.dart';
import 'widgets/profiles.dart';
import 'widgets/service_status.dart';

const _rowHeight = 64.0;
const _addRowHeight = 52.0;
const _hiddenTop = 24.0;
const _numberWidth = 28.0;
const _liftOverhang = 8.0;
const _roomDuration = Duration(milliseconds: 260);
const _appearDuration = Duration(milliseconds: 200);
const _appearScale = 0.92;

/// Edits the shown modules as rows: a removable one carries a remove
/// square, a held one drags by its handle, and the rest wait below.
class DashboardEditor extends ConsumerStatefulWidget {
  const DashboardEditor({
    super.key,
    required this.platform,
    required this.widgets,
    required this.padding,
    required this.onDone,
  });

  final SupportPlatform platform;
  final List<DashboardWidget> widgets;
  final EdgeInsets padding;
  final VoidCallback onDone;

  @override
  ConsumerState<DashboardEditor> createState() => _DashboardEditorState();
}

class _DashboardEditorState extends ConsumerState<DashboardEditor> {
  /// The saved cards and any removed one still on its way out.
  late var _cards = widget.widgets;
  final _leaving = <DashboardWidget>{};
  final _entering = <DashboardWidget>{};

  List<DashboardWidget> get _shown => [
    for (final card in _cards)
      if (!_leaving.contains(card)) card,
  ];

  @override
  void didUpdateWidget(DashboardEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(widget.widgets, _shown)) {
      _cards = widget.widgets;
      _leaving.clear();
      _entering.clear();
    }
  }

  void _save() {
    final shown = _shown;
    ref
        .read(appSettingProvider.notifier)
        .update(
          (state) => state.copyWith(
            dashboardWidgets: _keepingOtherPlatforms(
              state.dashboardWidgets,
              shown,
            ),
          ),
        );
  }

  /// Cards this platform cannot show stay where they were among the rest.
  List<DashboardWidget> _keepingOtherPlatforms(
    List<DashboardWidget> saved,
    List<DashboardWidget> shown,
  ) {
    final result = [...shown];
    var at = 0;
    for (final card in saved) {
      if (card.platforms.contains(widget.platform)) {
        final index = result.indexOf(card);
        if (index != -1) at = index + 1;
      } else {
        result.insert(at++, card);
      }
    }
    return result;
  }

  void _remove(DashboardWidget card) {
    setState(() => _leaving.add(card));
    _save();
  }

  void _add(DashboardWidget card) {
    setState(() {
      if (!_leaving.remove(card)) {
        _entering.add(card);
        _cards = [..._cards, card];
      }
    });
    _save();
  }

  void _reorder(int from, int to) {
    setState(() => _cards = _cards.copyAndReorder(from, to));
    _save();
  }

  void _settle(DashboardWidget card) {
    _entering.remove(card);
    if (mounted && _leaving.remove(card)) {
      setState(() => _cards = [..._cards]..remove(card));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = _cards;
    final shown = _shown;
    final addable = [
      for (final card in DashboardWidget.values)
        if (card.platforms.contains(widget.platform) && !shown.contains(card))
          card,
    ];
    final appLocalizations = context.appLocalizations;
    final revealPadding = EdgeInsets.only(
      top: widget.padding.top,
      bottom: widget.padding.bottom,
    );
    return BackLayerScope(
      onBack: widget.onDone,
      child: SliverPadding(
        padding: widget.padding,
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverList.list(
              children: [
                Container(
                  padding: const EdgeInsets.only(top: 12, bottom: 16),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: context.colorScheme.onSurface),
                    ),
                  ),
                  child: Text(
                    appLocalizations.dashboardEditHint,
                    style: DashboardText.muted(context),
                  ),
                ),
                _SectionLabel(appLocalizations.dashboardShownSection),
              ],
            ),
            SliverReorderableList(
              itemCount: cards.length,
              itemBuilder: (_, index) {
                final card = cards[index];
                return _Presence(
                  key: ValueKey(card),
                  entering: _entering.contains(card),
                  leaving: _leaving.contains(card),
                  revealPadding: revealPadding,
                  onSettled: () => _settle(card),
                  child: ReorderableDelayedDragStartListener(
                    index: index,
                    child: _EditRow(
                      item: card,
                      index: index,
                      onRemove: card.removable ? () => _remove(card) : null,
                    ),
                  ),
                );
              },
              proxyDecorator: (_, index, _) =>
                  _EditRow(item: cards[index], index: index, lifted: true),
              onReorderItem: _reorder,
            ),
            if (addable.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.only(top: _hiddenTop),
                sliver: SliverList.list(
                  children: [
                    _SectionLabel(
                      appLocalizations.dashboardHiddenSection,
                      count: addable.length,
                    ),
                    for (final card in addable)
                      _AddRow(item: card, onAdd: () => _add(card)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Brings an added card in once its room has opened and scrolled into view,
/// and takes a removed one out before closing its room, so the cards around
/// it slide instead of jumping.
class _Presence extends StatefulWidget {
  const _Presence({
    super.key,
    required this.entering,
    required this.leaving,
    required this.revealPadding,
    required this.onSettled,
    required this.child,
  });

  final bool entering;
  final bool leaving;

  /// What floats over the viewport's edges, kept clear of an opening room.
  final EdgeInsets revealPadding;
  final VoidCallback onSettled;
  final Widget child;

  @override
  State<_Presence> createState() => _PresenceState();
}

class _PresenceState extends State<_Presence>
    with SingleTickerProviderStateMixin {
  final _content = GlobalKey();
  late final _controller = AnimationController(
    vsync: this,
    value: widget.entering ? 0 : 1,
  );
  late final _roomShare =
      _roomDuration.inMicroseconds /
      (_roomDuration + _appearDuration).inMicroseconds;
  late final _room = CurvedAnimation(
    parent: _controller,
    curve: Interval(0, _roomShare, curve: Curves.easeOutCubic),
    reverseCurve: Interval(0, _roomShare, curve: Curves.easeInCubic),
  );
  late final _appear = CurvedAnimation(
    parent: _controller,
    curve: Interval(_roomShare, 1, curve: Curves.easeOutCubic),
  );
  VoidCallback? _follow;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller.duration = context.motionDuration(
      _roomDuration + _appearDuration,
    );
    if (widget.entering && _controller.isDismissed) {
      _run();
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  @override
  void didUpdateWidget(_Presence oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving != oldWidget.leaving) {
      _run();
    }
  }

  @override
  void dispose() {
    _stopFollowing();
    _room.dispose();
    _appear.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _run() {
    final run = widget.leaving ? _controller.reverse() : _controller.forward();
    run.then((_) {
      if (mounted) {
        widget.onSettled();
      }
    });
  }

  void _reveal() {
    final box = _content.currentContext?.findRenderObject();
    final position = Scrollable.maybeOf(context)?.position;
    if (!mounted || box is! RenderBox || !box.hasSize || position == null) {
      return;
    }
    final viewport = RenderAbstractViewport.maybeOf(box);
    if (viewport == null) {
      return;
    }
    final rect = widget.revealPadding.inflateRect(Offset.zero & box.size);
    final leading = viewport.getOffsetToReveal(box, 0, rect: rect).offset;
    final trailing = viewport.getOffsetToReveal(box, 1, rect: rect).offset;
    final from = position.pixels;
    final to = clampDouble(
      trailing > leading ? leading : clampDouble(from, trailing, leading),
      position.minScrollExtent,
      position.maxScrollExtent + box.size.height * (1 - _room.value),
    );
    if ((to - from).abs() < precisionErrorTolerance) {
      return;
    }
    // Moved once each frame has laid the grown room out: a jump past the old
    // scroll end would send the position bouncing back to it.
    void follow() {
      final room = _room.value;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && position.hasPixels) {
          position.jumpTo(lerpDouble(from, to, room)!);
        }
      });
      if (room == 1) {
        _stopFollowing();
      }
    }

    _follow = follow;
    _room.addListener(follow);
  }

  void _stopFollowing() {
    final follow = _follow;
    if (follow != null) {
      _room.removeListener(follow);
      _follow = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: widget.leaving,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) => Align(
          alignment: AlignmentDirectional.topStart,
          heightFactor: _room.value,
          child: KeyedSubtree(
            key: _content,
            child: Opacity(
              opacity: _appear.value,
              child: Transform.scale(
                scale: lerpDouble(_appearScale, 1, _appear.value)!,
                child: child,
              ),
            ),
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

/// A shown module as a row: its place in the order, its name over what it
/// now shows, and the handle it drags by; held, it turns to ink and reaches
/// past the column on both sides.
class _EditRow extends StatelessWidget {
  const _EditRow({
    required this.item,
    required this.index,
    this.onRemove,
    this.lifted = false,
  });

  final DashboardWidget item;
  final int index;
  final VoidCallback? onRemove;
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final colors = DashboardColors.of(context);
    final ink = lifted ? colors.page : colorScheme.onSurface;
    final mute = lifted ? colors.page : colorScheme.onSurfaceVariant;
    final label = item.label(context);
    final onRemove = this.onRemove;
    final row = Row(
      spacing: 8,
      children: [
        if (onRemove != null)
          _SquareButton(
            glyph: AppGlyphs.remove,
            tooltip: '${context.appLocalizations.remove} $label',
            color: ink,
            onPressed: lifted ? null : onRemove,
          )
        else
          SizedBox.square(
            dimension: _SquareButton.size,
            child: Center(
              child: GlyphIcon(AppGlyphs.lock, size: 18, color: mute),
            ),
          ),
        SizedBox(
          width: _numberWidth,
          child: Text(
            (index + 1).toString().padLeft(2, '0'),
            style: DashboardText.label(context, color: mute),
          ),
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DashboardText.value(context, color: ink),
              ),
              _ModuleSummary(item: item, color: mute),
            ],
          ),
        ),
        ReorderableDragStartListener(
          index: index,
          enabled: !lifted,
          child: SizedBox.square(
            dimension: _SquareButton.size,
            child: Center(
              child: GlyphIcon(AppGlyphs.dragHandle, size: 20, color: ink),
            ),
          ),
        ),
      ],
    );
    if (lifted) {
      return LayoutBuilder(
        builder: (_, constraints) => OverflowBox(
          fit: OverflowBoxFit.deferToChild,
          minWidth: constraints.maxWidth + _liftOverhang * 2,
          maxWidth: constraints.maxWidth + _liftOverhang * 2,
          child: Material(
            color: colorScheme.onSurface,
            child: Container(
              constraints: const BoxConstraints(minHeight: _rowHeight),
              padding: const EdgeInsets.symmetric(horizontal: _liftOverhang),
              child: row,
            ),
          ),
        ),
      );
    }
    return Material(
      color: colors.page,
      child: Container(
        constraints: const BoxConstraints(minHeight: _rowHeight),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: colors.line)),
        ),
        child: row,
      ),
    );
  }
}

/// What a module shows right now, in a line, so a row can be told apart
/// without opening it; a module with nothing live to say gives its purpose.
class _ModuleSummary extends ConsumerWidget {
  const _ModuleSummary({required this.item, this.color});

  final DashboardWidget item;
  final Color? color;

  Widget _line(BuildContext context, String? text) {
    final summary = text ?? item.description(context);
    if (summary == null || summary.isEmpty) {
      return const SizedBox.shrink();
    }
    return Text(
      summary,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DashboardText.label(context, color: color),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    return switch (item) {
      DashboardWidget.outboundMode => _line(
        context,
        ref.watch(patchClashConfigProvider.select((state) => state.mode)).label,
      ),
      DashboardWidget.networkSpeed => _line(context, _speedOf(ref)),
      DashboardWidget.vpnButton => _line(context, vpnSummary(context, ref)),
      DashboardWidget.networkTakeover => _line(
        context,
        networkTakeoverSummary(context, ref),
      ),
      DashboardWidget.serviceStatus => _line(
        context,
        serviceStatusSummary(context, ref),
      ),
      DashboardWidget.profiles => _line(context, switch (ref.watch(
        currentProfileProvider,
      )) {
        final profile? => profileSummary(profile),
        null => null,
      }),
      DashboardWidget.proxyGroups => _line(context, _groupsOf(context, ref)),
      DashboardWidget.connectionStats => ThrottledCount(
        provider: requestCountProvider,
        builder: (_, requests) => ThrottledCount(
          provider: dnsQueryCountProvider,
          builder: (context, dns) => _line(
            context,
            '${appLocalizations.requestCountShort(dashboardCount(requests))}'
            ' · ${appLocalizations.dnsCountShort(dashboardCount(dns))}',
          ),
        ),
      ),
      DashboardWidget.intranetIp => _line(context, ref.watch(localIpProvider)),
      DashboardWidget.currentOutbound ||
      DashboardWidget.memoryInfo => _line(context, null),
    };
  }

  String _speedOf(WidgetRef ref) {
    final last = ref.watch(
      trafficsProvider.select((state) => state.list.safeLast(const Traffic())),
    );
    return '↑ ${dashboardTraffic(last.up)}/s · ↓ ${dashboardTraffic(last.down)}/s';
  }

  String? _groupsOf(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(visibleGroupsStateProvider).value;
    final first = groups.firstOrNull;
    if (first == null) {
      return null;
    }
    final node = ref.watch(selectedProxyNameProvider(first.name));
    return [
      context.appLocalizations.dashboardGroupCount(groups.length),
      if (node != null && node.isNotEmpty) '${first.name} → $node',
    ].join(' · ');
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {this.count});

  final String text;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final style = DashboardText.label(context);
    return Container(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: context.colorScheme.onSurface)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(text, style: style),
          if (count case final count?) Text('$count', style: style),
        ],
      ),
    );
  }
}

class _AddRow extends StatelessWidget {
  const _AddRow({required this.item, required this.onAdd});

  final DashboardWidget item;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final label = item.label(context);
    return Container(
      constraints: const BoxConstraints(minHeight: _addRowHeight),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: DashboardColors.of(context).line),
        ),
      ),
      child: Row(
        spacing: 8,
        children: [
          _SquareButton(
            glyph: AppGlyphs.add,
            tooltip: '${context.appLocalizations.add} $label',
            color: context.colorScheme.onSurface,
            onPressed: onAdd,
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: 12,
              children: [
                Text(label, maxLines: 1, style: DashboardText.value(context)),
                Flexible(child: _ModuleSummary(item: item)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A 44 dp target around a 28 dp square drawn in a 2 dp ink line.
class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.glyph,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  static const size = 44.0;

  final Glyph glyph;
  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        minimumSize: const Size.square(size),
        fixedSize: const Size.square(size),
        shape: AppShape.none,
        foregroundColor: color,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: onPressed,
      icon: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(border: Border.all(color: color, width: 2)),
        child: Center(child: GlyphIcon(glyph, size: 14, color: color)),
      ),
    );
  }
}

/// Ends edit mode from where the run control stands outside it.
class DashboardDoneBar extends StatelessWidget {
  const DashboardDoneBar({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final page = DashboardColors.of(context).page;
    return Material(
      color: colorScheme.onSurface,
      child: InkWell(
        customBorder: AppShape.none,
        onTap: onDone,
        child: Container(
          height: 72,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            context.appLocalizations.done,
            style: DashboardText.figure(context, 28, color: page),
          ),
        ),
      ),
    );
  }
}
