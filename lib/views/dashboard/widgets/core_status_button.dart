import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum StatusMarkKind { on, off, busy, error }

/// The small square beside a status: filled while on, hollow while off,
/// dashed while it changes, red when it failed.
class StatusMark extends StatelessWidget {
  const StatusMark(this.kind, {super.key});

  static const size = 8.0;

  final StatusMarkKind kind;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final color = switch (kind) {
      StatusMarkKind.on || StatusMarkKind.busy => colorScheme.onSurface,
      StatusMarkKind.off => colorScheme.onSurfaceVariant,
      StatusMarkKind.error => DashboardColors.of(context).stop,
    };
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MarkPainter(kind: kind, color: color),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.kind, required this.color});

  static const _stroke = 2.0;
  static const _dash = 2.0;

  final StatusMarkKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    switch (kind) {
      case StatusMarkKind.on || StatusMarkKind.error:
        canvas.drawRect(rect, Paint()..color = color);
      case StatusMarkKind.off:
        canvas.drawRect(
          rect.deflate(_stroke / 2),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = _stroke,
        );
      case StatusMarkKind.busy:
        final paint = Paint()..color = color;
        for (var x = 0.0; x < size.width; x += _dash * 2) {
          canvas
            ..drawRect(Rect.fromLTWH(x, 0, _dash, _stroke), paint)
            ..drawRect(
              Rect.fromLTWH(x, size.height - _stroke, _dash, _stroke),
              paint,
            );
        }
        for (var y = 0.0; y < size.height; y += _dash * 2) {
          canvas
            ..drawRect(Rect.fromLTWH(0, y, _stroke, _dash), paint)
            ..drawRect(
              Rect.fromLTWH(size.width - _stroke, y, _stroke, _dash),
              paint,
            );
        }
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}

Future<void> restartCoreWithConfirm(BuildContext context, WidgetRef ref) async {
  final coreStatus = ref.read(coreStatusProvider);
  if (coreStatus == CoreStatus.connecting) {
    return;
  }
  final tip = coreStatus == CoreStatus.connected
      ? context.appLocalizations.forceRestartCoreTip
      : context.appLocalizations.restartCoreTip;
  final res = await dialogs.showMessage(message: TextSpan(text: tip));
  if (res != true || !context.mounted) {
    return;
  }
  try {
    await ref.read(coreActionProvider.notifier).restartCore();
  } catch (error) {
    dialogs.showNotifier(error.toString(), level: MessageLevel.error);
  }
}

/// What the proxy is doing and for how long, as the header says it.
class RunStatus extends ConsumerWidget {
  const RunStatus({super.key, this.showUptime = true});

  final bool showUptime;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _StatusLine(state: _runStateOf(context, ref, showUptime));
  }
}

typedef _RunState = ({StatusMarkKind mark, String label, String? uptime});

_RunState _runStateOf(BuildContext context, WidgetRef ref, bool showUptime) {
  final appLocalizations = context.appLocalizations;
  final isStart = ref.watch(isStartProvider);
  if (isStart && ref.watch(suspendProvider)) {
    return (
      mark: StatusMarkKind.busy,
      label: appLocalizations.suspended,
      uptime: null,
    );
  }
  if (!isStart) {
    return (
      mark: StatusMarkKind.off,
      label: appLocalizations.notRunning,
      uptime: null,
    );
  }
  return (
    mark: StatusMarkKind.on,
    label: appLocalizations.running,
    uptime: showUptime ? getTimeText(ref.watch(runTimeProvider)) : null,
  );
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.state, this.color});

  final _RunState state;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        StatusMark(state.mark),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 8,
            children: [
              Flexible(
                child: Text(
                  state.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashboardText.status(context).copyWith(color: color),
                ),
              ),
              if (state.uptime case final uptime?)
                Text(uptime, maxLines: 1, style: DashboardText.uptime(context)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The header's status on desktop, where the Core runs apart from the app:
/// while the Core is down or starting it says so, and a press restarts it.
class CoreStatusButton extends ConsumerStatefulWidget {
  const CoreStatusButton({super.key, this.showUptime = true});

  final bool showUptime;

  @override
  ConsumerState<CoreStatusButton> createState() => _CoreStatusButtonState();
}

class _CoreStatusButtonState extends ConsumerState<CoreStatusButton> {
  static const _holdDuration = Duration(milliseconds: 600);

  Timer? _holdTimer;
  CoreStatus _status = CoreStatus.disconnected;

  @override
  void initState() {
    super.initState();
    _status = ref.read(coreStatusProvider);
    ref.listenManual(coreStatusProvider, (_, next) {
      _onStatusChanged(next);
    });
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  void _onStatusChanged(CoreStatus next) {
    setState(() {
      _status = next;
      switch (next) {
        case CoreStatus.connecting:
          _holdTimer ??= Timer(_holdDuration, () {
            if (mounted) {
              setState(() {
                _holdTimer = null;
              });
            }
          });
          break;
        case CoreStatus.disconnected:
          _holdTimer?.cancel();
          _holdTimer = null;
          break;
        case CoreStatus.connected:
          break;
      }
    });
  }

  Future<void> _handleConnection() async {
    if (_holdTimer != null) {
      return;
    }
    await restartCoreWithConfirm(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final coreStatus = _holdTimer != null ? CoreStatus.connecting : _status;
    final appLocalizations = context.appLocalizations;
    final failed = coreStatus == CoreStatus.disconnected;
    final _RunState state = switch (coreStatus) {
      CoreStatus.connecting => (
        mark: StatusMarkKind.busy,
        label: appLocalizations.connecting,
        uptime: null,
      ),
      CoreStatus.disconnected => (
        mark: StatusMarkKind.error,
        label: appLocalizations.coreFailed,
        uptime: null,
      ),
      CoreStatus.connected => _runStateOf(context, ref, widget.showUptime),
    };
    return Tooltip(
      message: appLocalizations.coreStatus,
      child: TextButton(
        key: ValueKey(coreStatus),
        onPressed: coreStatus == CoreStatus.connecting
            ? null
            : _handleConnection,
        style:
            TextButton.styleFrom(
              shape: AppShape.none,
              foregroundColor: context.colorScheme.onSurface,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 44),
            ).copyWith(
              overlayColor: WidgetStatePropertyAll(
                context.colorScheme.onSurface.withValues(alpha: 0.06),
              ),
            ),
        child: _StatusLine(
          state: state,
          color: failed ? DashboardColors.of(context).stop : null,
        ),
      ),
    );
  }
}
