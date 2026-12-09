import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/dashboard.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

void main() {
  test('the window width picks the density and the grid', () {
    DashboardDensity of(double width) => DashboardDensity.of(Size(width, 800));

    expect(of(1440), DashboardDensity.standard);
    expect(of(1040), DashboardDensity.standard);
    expect(of(1039), DashboardDensity.compact);
    expect(of(640), DashboardDensity.compact);
    expect(of(639), DashboardDensity.mobile);

    final wide = SwissGrid.of(1440);
    expect((wide.margin, wide.gutter, wide.columns), (64, 24, 12));
    expect(wide.span(12), closeTo(1312, 0.001));
    final medium = SwissGrid.of(960);
    expect((medium.margin, medium.gutter), (32, 16));
    expect(medium.pairsQuarters, isFalse);
    final narrow = SwissGrid.of(700);
    expect((narrow.margin, narrow.gutter), (24, 16));
    expect(narrow.pairsQuarters, isTrue);
    final phone = SwissGrid.of(390);
    expect((phone.margin, phone.gutter, phone.columns), (20, 12, 4));
  });

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    globalState.container = container;
  });

  tearDown(() => container.dispose());

  Future<void> pumpDashboard(
    WidgetTester tester,
    Size size, {
    SupportPlatform platform = SupportPlatform.MacOS,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container.read(viewSizeProvider.notifier).value = size;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(child: DashboardView(platform: platform)),
      ),
    );
    await tester.pump();
  }

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  Rect rectOf(WidgetTester tester, Finder finder) =>
      tester.getRect(finder.first);

  testWidgets('a wide window sets the modules on its twelve columns', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(1440, 1000));
    final grid = SwissGrid.of(1440);
    final quarter = grid.span(3) + grid.gutter;
    double column(int index) => grid.margin + index * quarter;

    final exit = rectOf(tester, find.byType(CurrentOutboundCard));
    final start = rectOf(tester, find.byType(DashboardStartButton));
    expect(exit.left, grid.margin);
    expect(exit.width, closeTo(grid.span(12), 0.01));
    expect(start.width, closeTo(grid.span(2), 0.01));
    expect(start.height, closeTo(start.width, 0.01));
    expect(start.right, closeTo(1440 - grid.margin, 0.01));

    final mode = rectOf(tester, find.byType(OutboundModeCard));
    final systemProxy = rectOf(tester, find.byType(NetworkTakeoverTile));
    final tun = tester.getRect(find.byType(NetworkTakeoverTile).last);
    expect(mode.top, greaterThan(exit.bottom));
    expect(mode.width, closeTo(grid.span(6), 0.01));
    expect(systemProxy.left, closeTo(column(2), 0.01));
    expect(tun.left, closeTo(column(3), 0.01));
    expect(systemProxy.top, mode.top);

    final upload = rectOf(tester, find.byType(SpeedCard));
    final download = tester.getRect(find.byType(SpeedCard).last);
    final service = rectOf(tester, find.byType(ServiceStatusCard));
    final connections = rectOf(tester, find.byType(ConnectionStatsCard));
    expect(upload.top, greaterThan(mode.bottom));
    expect(upload.width, closeTo(grid.span(3), 0.01));
    for (final (index, rect) in [
      upload,
      download,
      service,
      connections,
    ].indexed) {
      expect(rect.left, closeTo(column(index), 0.01));
      expect(rect.top, upload.top);
    }

    final groups = rectOf(tester, find.byType(ProxyGroupsCard));
    final profile = rectOf(tester, find.byType(ProfilesCard));
    final device = rectOf(tester, find.byType(DeviceCard));
    expect(groups.top, greaterThan(upload.bottom));
    expect(groups.width, closeTo(grid.span(6), 0.01));
    expect(profile.left, closeTo(column(2), 0.01));
    expect(device.left, closeTo(column(3), 0.01));
    expect(device.right, closeTo(1440 - grid.margin, 0.01));
    expect(tester.takeException(), isNull);

    await teardown(tester);
  });

  testWidgets('a medium window keeps the rows on a tighter grid', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(960, 1000));
    final grid = SwissGrid.of(960);

    final exit = rectOf(tester, find.byType(CurrentOutboundCard));
    final start = rectOf(tester, find.byType(DashboardStartButton));
    final upload = rectOf(tester, find.byType(SpeedCard));
    expect(exit.left, 32);
    expect(start.right, closeTo(960 - 32, 0.01));
    expect(upload.width, closeTo(grid.span(3), 0.01));
    expect(rectOf(tester, find.byType(ConnectionStatsCard)).top, upload.top);
    expect(tester.takeException(), isNull);

    await teardown(tester);
  });

  testWidgets('a narrow window gives each quarter module half the row', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(720, 1200));
    final grid = SwissGrid.of(720);

    final upload = rectOf(tester, find.byType(SpeedCard));
    final download = tester.getRect(find.byType(SpeedCard).last);
    final service = rectOf(tester, find.byType(ServiceStatusCard));
    final groups = rectOf(tester, find.byType(ProxyGroupsCard));
    expect(upload.width, closeTo(grid.span(6), 0.01));
    expect(download.top, upload.top);
    expect(service.top, greaterThan(upload.bottom));
    expect(service.left, grid.margin);
    expect(groups.width, closeTo(grid.span(12), 0.01));
    expect(tester.takeException(), isNull);

    await teardown(tester);
  });

  testWidgets('a platform without the takeover switches shows the VPN one', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      const Size(1440, 1000),
      platform: SupportPlatform.Android,
    );

    expect(find.byType(VpnTile), findsOneWidget);
    expect(find.byType(NetworkTakeoverTile), findsNothing);
    expect(tester.takeException(), isNull);

    await teardown(tester);
  });

  testWidgets('larger text keeps every row free of overflow', (tester) async {
    for (final size in const [Size(1440, 1000), Size(860, 1000)]) {
      await pumpDashboard(tester, size, textScale: 1.4);
      expect(tester.takeException(), isNull);
      await teardown(tester);
    }
  });

  testWidgets('a phone keeps the start square at the right while the modules '
      'scroll', (tester) async {
    await pumpDashboard(tester, const Size(390, 844));

    final square = rectOf(tester, find.byType(DashboardStartButton));
    expect(square.size, const Size.square(80));
    expect(square.right, closeTo(390 - 20, 0.01));
    expect(square.bottom, closeTo(844 - 12, 0.01));
    expect(
      find.descendant(
        of: find.byType(CurrentOutboundCard),
        matching: find.byType(DashboardStartButton),
      ),
      findsNothing,
    );

    await tester.drag(find.byType(CurrentOutboundCard), const Offset(0, -400));
    await tester.pump();
    expect(rectOf(tester, find.byType(DashboardStartButton)), square);
    expect(tester.takeException(), isNull);

    await teardown(tester);
  });

  testWidgets('the mobile start square grows with text on a phone', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      const Size(390, 844),
      platform: SupportPlatform.Android,
      textScale: 1.4,
    );

    final square = rectOf(tester, find.byType(DashboardStartButton));
    expect(square.width, closeTo(80 * 1.4, 0.01));
    expect(square.height, closeTo(square.width, 0.01));
    expect(square.right, closeTo(390 - dashboardMobileSideOf(390), 0.01));
    expect(tester.takeException(), isNull);

    await teardown(tester);
  });
}
