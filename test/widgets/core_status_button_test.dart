import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/widgets/core_status_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';

Finder get _busy => find.byWidgetPredicate(
  (widget) => widget is StatusMark && widget.kind == StatusMarkKind.busy,
);

void main() {
  testWidgets(
    'holds connecting for the minimum duration after a fast restart',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      globalState.container = container;
      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TestApp(
            includeNavigatorKey: false,
            homeBuilder: (child) => Scaffold(body: Center(child: child)),
            child: const CoreStatusButton(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Not running'), findsOneWidget);
      expect(_busy, findsNothing);

      container.read(coreStatusProvider.notifier).value = CoreStatus.connecting;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_busy, findsOneWidget);
      expect(find.text('Not running'), findsNothing);

      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
      await tester.pump();
      expect(_busy, findsOneWidget);
      expect(find.text('Not running'), findsNothing);

      await tester.pump(const Duration(milliseconds: 199));
      expect(_busy, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Not running'), findsOneWidget);
      expect(_busy, findsNothing);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Not running'), findsOneWidget);
    },
  );

  testWidgets(
    'shows disconnected immediately when restart fails during the hold',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      globalState.container = container;
      container.read(coreStatusProvider.notifier).value = CoreStatus.connected;

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TestApp(
            includeNavigatorKey: false,
            homeBuilder: (child) => Scaffold(body: Center(child: child)),
            child: const CoreStatusButton(),
          ),
        ),
      );
      await tester.pump();

      container.read(coreStatusProvider.notifier).value = CoreStatus.connecting;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(_busy, findsOneWidget);

      container.read(coreStatusProvider.notifier).value =
          CoreStatus.disconnected;
      await tester.pump();
      expect(find.text('Core failed'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Core failed'), findsOneWidget);
      expect(_busy, findsNothing);

      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Core failed'), findsOneWidget);
      expect(_busy, findsNothing);
    },
  );

  testWidgets(
    'keeps the status label and progress visible on desktop and mobile',
    (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      globalState.container = container;
      container.read(coreStatusProvider.notifier).value =
          CoreStatus.disconnected;

      Future<void> pumpAt(Size size) async {
        container.read(viewSizeProvider.notifier).value = size;
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: TestApp(
              includeNavigatorKey: false,
              homeBuilder: (child) => Scaffold(body: Center(child: child)),
              child: const CoreStatusButton(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
      }

      await pumpAt(const Size(1200, 800));
      expect(find.text('Core failed'), findsOneWidget);

      await pumpAt(const Size(400, 800));
      expect(find.text('Core failed'), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Tooltip && widget.message == 'Core status',
        ),
        findsOneWidget,
      );

      container.read(coreStatusProvider.notifier).value = CoreStatus.connecting;
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Connecting…'), findsOneWidget);
      expect(find.byType(TextButton), findsOneWidget);
      expect(_busy, findsOneWidget);
    },
  );

  testWidgets('does not clip a connecting state longer than the hold', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(coreStatusProvider.notifier).value = CoreStatus.connected;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          homeBuilder: (child) => Scaffold(body: Center(child: child)),
          child: const CoreStatusButton(),
        ),
      ),
    );
    await tester.pump();

    container.read(coreStatusProvider.notifier).value = CoreStatus.connecting;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(_busy, findsOneWidget);

    container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Not running'), findsOneWidget);
    expect(_busy, findsNothing);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Not running'), findsOneWidget);
  });

  testWidgets('holds connecting when restarting from disconnected', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    globalState.container = container;
    container.read(coreStatusProvider.notifier).value = CoreStatus.disconnected;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          includeNavigatorKey: false,
          homeBuilder: (child) => Scaffold(body: Center(child: child)),
          child: const CoreStatusButton(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Core failed'), findsOneWidget);

    container.read(coreStatusProvider.notifier).value = CoreStatus.connecting;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(_busy, findsOneWidget);
    expect(find.text('Core failed'), findsNothing);

    container.read(coreStatusProvider.notifier).value = CoreStatus.connected;
    await tester.pump();
    expect(_busy, findsOneWidget);

    await tester.pump(const Duration(milliseconds: 199));
    expect(_busy, findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Not running'), findsOneWidget);
    expect(_busy, findsNothing);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Not running'), findsOneWidget);
  });
}
