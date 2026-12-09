import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

const _mobilePadding = EdgeInsets.only(top: 12, bottom: 16);
const _rule = 2.0;
const _controlHeight = 48.0;

/// A module of the dashboard. On a phone each stands under a rule of its
/// own; on desktop the grid draws one over each row of modules instead.
class DashboardCard extends StatelessWidget {
  const DashboardCard({
    super.key,
    this.padding,
    this.onTap,
    this.semanticLabel,
    required this.child,
  });

  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mobile = !DashboardDensityScope.of(context).isDesktop;
    final content = Padding(
      padding: padding ?? (mobile ? _mobilePadding : EdgeInsets.zero),
      child: child,
    );
    return Semantics(
      container: true,
      label: semanticLabel,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: mobile
              ? Border(top: BorderSide(color: context.colorScheme.onSurface))
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: onTap == null
              ? content
              : FocusRing(
                  shape: AppShape.none,
                  child: InkWell(
                    customBorder: AppShape.none,
                    onTap: onTap,
                    child: content,
                  ),
                ),
        ),
      ),
    );
  }
}

/// A module's label, in the secondary color; with [onTap] it carries an
/// arrow and opens the page or sheet the module sums up.
class DashboardCardHeader extends StatelessWidget {
  const DashboardCardHeader({
    super.key,
    required this.title,
    this.onTap,
    this.trailing,
  });

  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final mobile = !DashboardDensityScope.of(context).isDesktop;
    final style = DashboardText.label(context);
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: mobile ? 36 : 24),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          ?trailing,
          if (onTap != null) ExcludeSemantics(child: Text('→', style: style)),
        ],
      ),
    );
    if (onTap == null) {
      return row;
    }
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      onTap: onTap,
      child: FocusRing(
        shape: AppShape.none,
        child: InkWell(customBorder: AppShape.none, onTap: onTap, child: row),
      ),
    );
  }
}

/// Underlined text that acts, as the design sets a link inside a line.
class DashboardLink extends StatelessWidget {
  const DashboardLink({
    super.key,
    required this.label,
    required this.onTap,
    this.minHeight = 32,
    this.style,
  });

  final String label;
  final VoidCallback onTap;
  final double minHeight;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FocusRing(
        shape: AppShape.none,
        child: InkWell(
          customBorder: AppShape.none,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Align(
              widthFactor: 1,
              alignment: AlignmentDirectional.centerStart,
              child: Text(label, style: style ?? DashboardText.link(context)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A value under its label, as the exit and the device facts are set.
class DashboardFact extends StatelessWidget {
  const DashboardFact({super.key, required this.label, required this.value});

  final String label;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: DashboardText.label(context),
        ),
        value,
      ],
    );
  }
}

class DashboardFactText extends StatelessWidget {
  const DashboardFactText(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: DashboardText.value(context, color: color),
    );
  }
}

/// A number set large with its unit after it, on one baseline.
class DashboardFigure extends StatelessWidget {
  const DashboardFigure({
    super.key,
    required this.value,
    required this.unit,
    required this.size,
  });

  final String value;
  final String unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: 6,
      children: [
        Text(value, maxLines: 1, style: DashboardText.figure(context, size)),
        Text(unit, maxLines: 1, style: DashboardText.unit(context)),
      ],
    );
  }
}

/// Cut short past [_minScale]: an IPv6 address shrunk any further is unreadable.
class DashboardFitText extends StatelessWidget {
  const DashboardFitText(this.text, {super.key, required this.style});

  static const _minScale = 0.75;

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = globalState.measure
            .computeTextSize(Text(text, style: style))
            .width;
        if (width * _minScale <= constraints.maxWidth) {
          return FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(text, maxLines: 1, style: style),
          );
        }
        return TooltipText(
          text: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        );
      },
    );
  }
}

/// One of several choices, as segments in a 2 dp ink frame; the chosen one
/// is filled with ink.
class DashboardSegmented<T> extends StatelessWidget {
  const DashboardSegmented({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.height = _controlHeight,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onSelected;
  final double height;

  @override
  Widget build(BuildContext context) {
    final ink = context.colorScheme.onSurface;
    return Container(
      height: height * DashboardDensityScope.scaleOf(context),
      decoration: BoxDecoration(
        border: Border.all(color: ink, width: _rule),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, value) in values.indexed)
            Expanded(
              child: _Segment(
                label: labelOf(value),
                selected: value == selected,
                divided: index > 0,
                onTap: () => onSelected(value),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.selected,
    required this.divided,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool divided;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final ink = colorScheme.onSurface;
    final page = DashboardColors.of(context).page;
    final style = selected
        ? DashboardText.value(context, color: page)
        : DashboardText.body(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: divided
              ? BorderDirectional(
                  start: BorderSide(color: ink, width: _rule),
                )
              : null,
        ),
        child: FocusRing(
          shape: AppShape.none,
          child: Material(
            color: selected ? ink : Colors.transparent,
            child: InkWell(
              customBorder: AppShape.none,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: style,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A square switch: a 2 dp ink track whose knob crosses over and fills it
/// while on, with its state spelled out beside it.
class DashboardSwitch extends StatelessWidget {
  const DashboardSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    this.showState = true,
  });

  static const _trackWidth = 52.0;
  static const _trackHeight = 28.0;
  static const _knob = 16.0;
  static const _gap = 14.0;

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String semanticLabel;
  final bool showState;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final ink = colorScheme.onSurface;
    final page = DashboardColors.of(context).page;
    final enabled = onChanged != null;
    final appLocalizations = context.appLocalizations;
    void flip() => onChanged?.call(!value);
    final track = AnimatedContainer(
      duration: context.motionDuration(commonDuration),
      width: _trackWidth,
      height: _trackHeight,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: value ? ink : Colors.transparent,
        border: Border.all(color: ink, width: _rule),
      ),
      child: AnimatedAlign(
        duration: context.motionDuration(commonDuration),
        curve: Curves.easeOutCubic,
        alignment: value
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,
        child: SizedBox.square(
          dimension: _knob,
          child: ColoredBox(color: value ? page : ink),
        ),
      ),
    );
    return Semantics(
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      onTap: enabled ? flip : null,
      excludeSemantics: true,
      child: Opacity(
        opacity: enabled ? 1 : 0.38,
        child: FocusRing(
          shape: AppShape.none,
          child: InkWell(
            customBorder: AppShape.none,
            onTap: enabled ? flip : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _controlHeight),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: _gap,
                children: [
                  track,
                  if (showState)
                    Text(
                      value
                          ? appLocalizations.switchOn
                          : appLocalizations.switchOff,
                      maxLines: 1,
                      style: DashboardText.value(context),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A setting's name with its switch at the end, for a phone's rows.
class DashboardSwitchRow extends StatelessWidget {
  const DashboardSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DashboardText.value(context),
          ),
        ),
        DashboardSwitch(
          value: value,
          onChanged: onChanged,
          semanticLabel: title,
        ),
      ],
    );
  }
}

/// A label at the start of a row and its value at the end.
class DashboardDetailRow extends StatelessWidget {
  const DashboardDetailRow({
    super.key,
    required this.label,
    required this.value,
    this.tooltip,
    this.onTap,
  });

  final String label;
  final String value;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 12,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DashboardText.muted(context),
            ),
          ),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: DashboardText.value(context),
            ),
          ),
        ],
      ),
    );
    final onTap = this.onTap;
    if (onTap == null) {
      return Semantics(label: label, value: value, child: row);
    }
    return Semantics(
      button: true,
      label: label,
      value: value,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: tooltip ?? label,
        excludeFromSemantics: true,
        child: FocusRing(
          shape: AppShape.none,
          child: InkWell(customBorder: AppShape.none, onTap: onTap, child: row),
        ),
      ),
    );
  }
}
