import 'dart:math' as math;

import 'package:fl_clash/ui/context.dart';
import 'package:fl_clash/ui/grid.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/scroll_behavior.dart';
import 'package:fl_clash/ui/shape.dart';
import 'package:fl_clash/ui/surface.dart';
import 'package:fl_clash/ui/typography.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

const _statusGap = 16.0;
const _itemGap = 8.0;
const _itemWidth = 48.0;
const _iconSize = 22.0;
const _phoneIconSize = 24.0;
const _markWidth = 2.0;
const _phoneItemHeight = 56.0;
const _brandSize = 20.0;
const _brandLeading = 24.0;

/// The app's name and status over the first quarter of the window's grid,
/// then its pages as icons; the current one stands in ink over a rule.
class NavigationTopBar extends StatefulWidget {
  const NavigationTopBar({
    super.key,
    required this.title,
    required this.labels,
    required this.glyphs,
    required this.selectedIndex,
    required this.onSelected,
    this.leadingInset = 0,
    this.status,
    this.trailing,
    this.onDragStart,
    this.onDoubleTap,
  }) : assert(labels.length == glyphs.length);

  static const height = 72.0;

  final String title;
  final List<String> labels;
  final List<Glyph> glyphs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Room for window controls drawn over the bar's start.
  final double leadingInset;

  /// A quiet note on the app beside its name, kept apart from the window's
  /// buttons at the other end.
  final Widget? status;

  /// Sits at the bar's top end, where a window's own buttons go.
  final Widget? trailing;

  /// The bar stands in for the window's title bar, so its gaps move it.
  final VoidCallback? onDragStart;
  final VoidCallback? onDoubleTap;

  @override
  State<NavigationTopBar> createState() => _NavigationTopBarState();
}

class _NavigationTopBarState extends State<NavigationTopBar> {
  final _itemKeys = <int, GlobalKey>{};
  double? _navigationWidth;
  var _revealPending = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _revealSelected();
  }

  @override
  void didUpdateWidget(NavigationTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        !listEquals(oldWidget.labels, widget.labels)) {
      _revealSelected();
    }
  }

  void _revealSelected() {
    if (_revealPending) return;
    _revealPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealPending = false;
      if (!mounted) return;
      final itemContext = _itemKeys[widget.selectedIndex]?.currentContext;
      if (itemContext != null) {
        Scrollable.ensureVisible(itemContext);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    return SizedBox(
      height: textScaler.scale(NavigationTopBar.height),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: widget.onDragStart == null
                  ? null
                  : (_) => widget.onDragStart!(),
              onDoubleTap: widget.onDoubleTap,
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final grid = SwissGrid.of(constraints.maxWidth);
              final start = math.max(grid.margin, widget.leadingInset + 16);
              final brandEnd =
                  grid.margin + grid.span(grid.columns ~/ 4) + grid.gutter;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: start),
                  SizedBox(
                    width: math.max(0, brandEnd - start),
                    child: _Brand(
                      title: widget.title,
                      status: grid.columns == 4 ? null : widget.status,
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        if (_navigationWidth != constraints.maxWidth) {
                          _navigationWidth = constraints.maxWidth;
                          _revealSelected();
                        }
                        return ScrollConfiguration(
                          behavior: const HiddenBarScrollBehavior(),
                          child: SingleChildScrollView(
                            hitTestBehavior: HitTestBehavior.deferToChild,
                            scrollDirection: Axis.horizontal,
                            padding: EdgeInsetsDirectional.only(
                              end: grid.margin,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: _itemGap,
                              children: [
                                for (final (index, label)
                                    in widget.labels.indexed)
                                  _TopBarItem(
                                    key: _itemKeys.putIfAbsent(
                                      index,
                                      GlobalKey.new,
                                    ),
                                    label: label,
                                    glyph: widget.glyphs[index],
                                    selected: index == widget.selectedIndex,
                                    onTap: () => widget.onSelected(index),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (widget.trailing case final trailing?)
                    Align(alignment: Alignment.topCenter, child: trailing),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.title, required this.status});

  final String title;
  final Widget? status;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _statusGap,
      children: [
        Flexible(
          child: IgnorePointer(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  AppTextStyle.custom(
                    context,
                    size: _brandSize,
                    leading: _brandLeading,
                    weight: FontWeight.w700,
                  ).copyWith(
                    color: context.colorScheme.onSurface,
                    letterSpacing: -0.02 * _brandSize,
                  ),
            ),
          ),
        ),
        if (status case final status?)
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: status,
            ),
          ),
      ],
    );
  }
}

/// The phone's tab bar in the same voice: icons under a rule, the current
/// one marked from above.
class NavigationBottomBar extends StatelessWidget {
  const NavigationBottomBar({
    super.key,
    required this.labels,
    required this.glyphs,
    required this.selectedIndex,
    required this.onSelected,
  }) : assert(labels.length == glyphs.length);

  final List<String> labels;
  final List<Glyph> glyphs;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return ColoredBox(
      color: SurfaceLevel.page.colorOf(colorScheme),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final grid = SwissGrid.of(constraints.maxWidth);
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: grid.margin),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: colorScheme.onSurface)),
                ),
                child: Row(
                  spacing: grid.gutter,
                  children: [
                    for (final (index, label) in labels.indexed)
                      Expanded(
                        child: _BottomBarItem(
                          key: ValueKey(label),
                          label: label,
                          glyph: glyphs[index],
                          selected: index == selectedIndex,
                          onTap: () => onSelected(index),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BottomBarItem extends StatelessWidget {
  const _BottomBarItem({
    super.key,
    required this.label,
    required this.glyph,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Glyph glyph;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final ink = colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: FocusRing(
          shape: AppShape.none,
          standsOff: true,
          child: InkWell(
            onTap: onTap,
            customBorder: AppShape.none,
            hoverColor: ink.withValues(alpha: 0.06),
            focusColor: Colors.transparent,
            splashFactory: NoSplash.splashFactory,
            child: Container(
              constraints: const BoxConstraints(minHeight: _phoneItemHeight),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: selected ? ink : Colors.transparent,
                    width: _markWidth,
                  ),
                ),
              ),
              child: GlyphIcon(
                glyph,
                size: _phoneIconSize,
                color: selected ? ink : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBarItem extends StatelessWidget {
  const _TopBarItem({
    super.key,
    required this.label,
    required this.glyph,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Glyph glyph;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final ink = colorScheme.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: FocusRing(
          shape: AppShape.none,
          standsOff: true,
          child: InkWell(
            onTap: onTap,
            customBorder: AppShape.none,
            hoverColor: ink.withValues(alpha: 0.06),
            focusColor: Colors.transparent,
            splashFactory: NoSplash.splashFactory,
            child: Container(
              alignment: Alignment.center,
              constraints: const BoxConstraints(minWidth: _itemWidth),
              padding: const EdgeInsets.only(top: _markWidth),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: selected ? ink : Colors.transparent,
                    width: _markWidth,
                  ),
                ),
              ),
              child: GlyphIcon(
                glyph,
                size: _iconSize,
                color: selected ? ink : colorScheme.onSurfaceVariant,
                strokeWidth: 1.75,
                strokeCap: StrokeCap.square,
                strokeJoin: StrokeJoin.miter,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
