import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/dashboard.dart';
import 'package:fl_clash/views/dashboard/edit.dart';
import 'package:fl_clash/views/dashboard/widgets/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';
import '../../helpers/tooltip.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    container.listen(appSettingProvider, (_, _) {});
    globalState.container = container;
  });

  tearDown(() => container.dispose());

  List<DashboardWidget> saved() =>
      container.read(appSettingProvider).dashboardWidgets;

  void seed(List<DashboardWidget> widgets) => container
      .read(appSettingProvider.notifier)
      .update((state) => state.copyWith(dashboardWidgets: widgets));

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
  }

  Future<void> pumpDashboard(
    WidgetTester tester, {
    SupportPlatform platform = SupportPlatform.Android,
    Size size = const Size(412, 1400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    container.read(viewSizeProvider.notifier).value = size;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(child: DashboardView(platform: platform)),
      ),
    );
    await tester.pump();
  }

  Future<void> edit(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Edit'));
    await settle(tester);
  }

  Future<void> pumpEditor(
    WidgetTester tester, {
    SupportPlatform platform = SupportPlatform.Android,
    Size size = const Size(412, 1400),
  }) async {
    await pumpDashboard(tester, platform: platform, size: size);
    await edit(tester);
  }

  Finder shown(String label) => find.descendant(
    of: find.byType(SliverReorderableList),
    matching: find.text(label),
  );

  Finder row(String label) =>
      find.ancestor(of: shown(label), matching: find.byType(Material)).first;

  Finder handle(String label) => find.descendant(
    of: row(label),
    matching: find.byType(ReorderableDragStartListener),
  );

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('edit mode lists the saved modules in order above hidden ones', (
    tester,
  ) async {
    seed(const [
      DashboardWidget.currentOutbound,
      DashboardWidget.proxyGroups,
      DashboardWidget.networkSpeed,
    ]);
    await pumpEditor(tester);
    expect(find.byType(DashboardEditor), findsOneWidget);
    expect(
      tester.getTopLeft(shown('Status')).dy,
      lessThan(tester.getTopLeft(shown('Proxy group')).dy),
    );
    expect(
      tester.getTopLeft(shown('Proxy group')).dy,
      lessThan(tester.getTopLeft(shown('Network speed')).dy),
    );
    expect(findTooltip('Add Memory info'), findsOneWidget);
    expect(findTooltip('Add Traffic takeover'), findsNothing);
    expect(tester.takeException(), isNull);
    await teardown(tester);
  });

  testWidgets('the required status row has no remove action', (tester) async {
    seed(const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkSpeed,
      DashboardWidget.profiles,
    ]);
    await pumpEditor(tester);
    expect(findTooltip('Remove Status'), findsNothing);
    expect(findTooltip('Remove Network speed'), findsOneWidget);
    expect(findTooltip('Remove Profile'), findsOneWidget);
    await teardown(tester);
  });

  testWidgets('removing and adding a module persists each change immediately', (
    tester,
  ) async {
    seed(const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkSpeed,
      DashboardWidget.profiles,
    ]);
    await pumpEditor(tester);
    await tester.tap(findTooltip('Remove Network speed'));
    await tester.pump();
    expect(saved(), const [
      DashboardWidget.currentOutbound,
      DashboardWidget.profiles,
    ]);
    await settle(tester);
    expect(shown('Network speed'), findsNothing);
    await tester.tap(findTooltip('Add Network speed'));
    await settle(tester);
    expect(saved(), const [
      DashboardWidget.currentOutbound,
      DashboardWidget.profiles,
      DashboardWidget.networkSpeed,
    ]);
    expect(shown('Network speed'), findsOneWidget);
    expect(findTooltip('Add Network speed'), findsNothing);
    expect(tester.takeException(), isNull);
    await teardown(tester);
  });

  testWidgets('editing preserves the modules owned by another platform', (
    tester,
  ) async {
    seed(const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkTakeover,
      DashboardWidget.networkSpeed,
      DashboardWidget.profiles,
    ]);
    await pumpEditor(tester);
    await tester.tap(findTooltip('Remove Network speed'));
    await settle(tester);
    expect(saved(), const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkTakeover,
      DashboardWidget.profiles,
    ]);
    await teardown(tester);
  });

  testWidgets('a handle drags a module into its new saved order', (
    tester,
  ) async {
    seed(const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkSpeed,
      DashboardWidget.profiles,
    ]);
    await pumpEditor(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(handle('Profile')),
    );
    await tester.pump();
    for (var step = 0; step < 4; step++) {
      await gesture.moveBy(const Offset(0, -17));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await gesture.up();
    await settle(tester);
    expect(saved(), const [
      DashboardWidget.currentOutbound,
      DashboardWidget.profiles,
      DashboardWidget.networkSpeed,
    ]);
    expect(tester.takeException(), isNull);
    await teardown(tester);
  });

  testWidgets('a short press keeps the order and does not open a module', (
    tester,
  ) async {
    seed(const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkSpeed,
      DashboardWidget.profiles,
    ]);
    await pumpEditor(tester);
    await tester.tap(shown('Profile'));
    await settle(tester);
    expect(saved(), const [
      DashboardWidget.currentOutbound,
      DashboardWidget.networkSpeed,
      DashboardWidget.profiles,
    ]);
    expect(find.byType(DashboardEditor), findsOneWidget);
    expect(tester.takeException(), isNull);
    await teardown(tester);
  });

  testWidgets(
    'done replaces the start square with a full-width bar and restores it',
    (tester) async {
      seed(const [
        DashboardWidget.currentOutbound,
        DashboardWidget.networkSpeed,
      ]);
      await pumpDashboard(tester);
      final square = tester.getRect(find.byType(DashboardStartButton));
      expect(square.size, const Size.square(80));
      await edit(tester);
      expect(find.byType(DashboardStartButton), findsNothing);
      final done = tester.getRect(find.byType(DashboardDoneBar));
      expect(done.left, closeTo(20, 0.01));
      expect(done.right, closeTo(square.right, 0.01));
      expect(done.bottom, closeTo(square.bottom - 8, 0.01));
      expect(done.width, closeTo(412 - 20 * 2, 0.01));
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(find.byType(DashboardEditor), findsNothing);
      expect(tester.getRect(find.byType(DashboardStartButton)), square);
      expect(find.byType(CurrentOutboundCard), findsOneWidget);
      expect(find.byType(NetworkSpeedCard), findsOneWidget);
      expect(saved(), const [
        DashboardWidget.currentOutbound,
        DashboardWidget.networkSpeed,
      ]);
      await teardown(tester);
    },
  );

  testWidgets(
    'a narrow Windows editor supports a mouse and keeps a centred column',
    (tester) async {
      seed(const [
        DashboardWidget.currentOutbound,
        DashboardWidget.networkTakeover,
        DashboardWidget.profiles,
      ]);
      await pumpEditor(
        tester,
        platform: SupportPlatform.Windows,
        size: const Size(590, 1400),
      );
      expect(tester.getSize(row('Status')).width, 550);
      expect(tester.getCenter(row('Status')).dx, closeTo(295, 0.01));
      expect(findTooltip('Add VPN'), findsNothing);
      final gesture = await tester.startGesture(
        tester.getCenter(handle('Profile')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      for (var step = 0; step < 4; step++) {
        await gesture.moveBy(const Offset(0, -17));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await gesture.up();
      await settle(tester);
      expect(saved(), const [
        DashboardWidget.currentOutbound,
        DashboardWidget.profiles,
        DashboardWidget.networkTakeover,
      ]);
      await tester.tap(findTooltip('Remove Traffic takeover'));
      await settle(tester);
      expect(saved(), isNot(contains(DashboardWidget.networkTakeover)));
      expect(findTooltip('Add Traffic takeover'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await teardown(tester);
    },
  );

  testWidgets('widening to the fixed Windows grid ends editing', (
    tester,
  ) async {
    seed(const [DashboardWidget.currentOutbound, DashboardWidget.profiles]);
    await pumpEditor(tester, platform: SupportPlatform.Windows);
    tester.view.physicalSize = const Size(960, 1000);
    container.read(viewSizeProvider.notifier).value = const Size(960, 1000);
    await settle(tester);
    expect(find.byType(DashboardEditor), findsNothing);
    expect(find.bySemanticsLabel('Edit'), findsNothing);
    tester.view.physicalSize = const Size(412, 1400);
    container.read(viewSizeProvider.notifier).value = const Size(412, 1400);
    await settle(tester);
    expect(find.byType(DashboardEditor), findsNothing);
    expect(find.bySemanticsLabel('Edit'), findsOneWidget);
    await teardown(tester);
  });
}
