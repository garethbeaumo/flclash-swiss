import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:fl_clash/views/dashboard/widgets/proxy_groups.dart';
import 'package:fl_clash/views/proxies/proxies.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/tooltip.dart';
import '../../helpers/test_profiles.dart';

const _testUrl = 'https://test.example/generate_204';

Group _group(String name, List<String> proxies, {String? now}) => Group(
  type: GroupType.Selector,
  name: name,
  hidden: false,
  now: now,
  testUrl: _testUrl,
  all: [for (final proxy in proxies) Proxy(name: proxy, type: 'ss')],
);

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        profilesProvider.overrideWith(
          () => TestProfiles([
            const Profile(
              id: 1,
              label: 'P1',
              autoUpdateDuration: Duration.zero,
            ),
          ]),
        ),
        coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
      ],
    );
    globalState.container = container;
    container.listen(groupsProvider, (_, _) {});
    container.read(currentProfileIdProvider.notifier).value = 1;
    container.listen(proxiesStyleSettingProvider, (_, _) {});
    container
        .read(proxiesStyleSettingProvider.notifier)
        .update((state) => state.copyWith(type: ProxiesType.tab));
  });

  tearDown(() => container.dispose());

  Future<void> pumpCard(
    WidgetTester tester, {
    DashboardDensity density = DashboardDensity.standard,
    Size size = const Size(1200, 1000),
    double? width,
    double height = 420,
    Widget card = const ProxyGroupsCard(),
  }) async {
    container.read(viewSizeProvider.notifier).value = size;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final desktop = density.isDesktop;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width ?? (desktop ? 480 : 360),
                height: desktop ? height : null,
                child: DashboardDensityScope(
                  density: density,
                  scale: 1,
                  child: card,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder name(String text) => find.text(text, findRichText: true);

  Finder inSheet(Finder finder) =>
      find.descendant(of: find.byType(ProxiesView), matching: finder);

  testWidgets('empty modules distinguish missing groups from a stopped core', (
    tester,
  ) async {
    await pumpCard(tester);
    expect(find.text('No Proxy group yet'), findsOneWidget);
    container.read(coreStatusProvider.notifier).value = CoreStatus.disconnected;
    await tester.pump();
    expect(find.text('Core is not running'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the header counts all groups while the module lists three', (
    tester,
  ) async {
    container.read(groupsProvider.notifier).value = [
      for (var index = 0; index < 6; index++)
        _group('G$index', ['N$index'], now: 'N$index'),
    ];
    await pumpCard(tester);
    expect(find.text('Proxy group · 6'), findsOneWidget);
    for (var index = 0; index < 3; index++) {
      expect(name('G$index'), findsOneWidget);
      expect(name('N$index'), findsOneWidget);
    }
    expect(name('G3'), findsNothing);
    expect(find.byType(GroupMonogram), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the group and its node align in two columns at every width', (
    tester,
  ) async {
    container.read(groupsProvider.notifier).value = [
      _group('G0', ['N0'], now: 'N0'),
      _group('G1', ['N1'], now: 'N1'),
    ];
    for (final width in [640.0, 340.0]) {
      await pumpCard(tester, width: width);
      expect(
        tester.getTopLeft(name('G0')).dx,
        tester.getTopLeft(name('G1')).dx,
      );
      expect(
        tester.getTopLeft(name('N0')).dx,
        tester.getTopLeft(name('N1')).dx,
      );
      expect(
        tester.getTopLeft(name('N1')).dy,
        greaterThan(tester.getTopLeft(name('N0')).dy),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('each desktop row shows its selected node latency', (
    tester,
  ) async {
    container.read(groupsProvider.notifier).value = [
      _group('Auto', ['HK-01'], now: 'HK-01'),
      _group('Media', ['JP-01'], now: 'JP-01'),
    ];
    container.read(delayDataSourceProvider.notifier).value = {
      _testUrl: {'HK-01': 48, 'JP-01': -1},
    };
    await pumpCard(tester);
    expect(find.text('48 ms'), findsOneWidget);
    expect(find.text('Timeout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tile opens the sheet on its group', (tester) async {
    container.read(groupsProvider.notifier).value = [
      _group('Auto', ['HK-01']),
      _group('Media', ['JP-01', 'US-01'], now: 'JP-01'),
    ];
    await pumpCard(tester);

    await tester.tap(name('Media').first);
    await tester.pumpAndSettle();

    expect(inSheet(name('JP-01')), findsOneWidget);
    expect(inSheet(name('US-01')), findsOneWidget);
    expect(inSheet(name('HK-01')), findsNothing);
    expect(container.read(currentProfileProvider)!.currentGroupName, 'Media');
  });

  testWidgets('the sheet switches groups and picks a proxy', (tester) async {
    container.read(groupsProvider.notifier).value = [
      _group('Auto', ['HK-01', 'SG-01'], now: 'HK-01'),
      _group('Media', ['JP-01', 'US-01'], now: 'JP-01'),
    ];
    await pumpCard(tester, density: DashboardDensity.mobile);

    await tester.tap(find.byType(DashboardCardHeader).first);
    await tester.pumpAndSettle();
    expect(inSheet(name('HK-01')), findsOneWidget);

    await tester.tap(inSheet(name('Media')).first);
    await tester.pumpAndSettle();
    expect(inSheet(name('HK-01')), findsNothing);

    await tester.tap(inSheet(name('US-01')));
    await tester.pump();

    expect(container.read(currentProfileProvider)!.selectedMap, {
      'Media': 'US-01',
    });
    debouncer.cancel((FunctionTag.changeProxy, 'Media'));
  });

  testWidgets('the sheet searches apart from the proxies page', (tester) async {
    container.read(groupsProvider.notifier).value = [
      _group('Auto', ['HK-01', 'SG-01']),
    ];
    final query = queryProvider(QueryTag.proxies);
    container.listen(query, (_, _) {});
    container.read(query.notifier).value = 'HK';
    await pumpCard(tester);

    await tester.tap(name('Auto').first);
    await tester.pumpAndSettle();
    expect(inSheet(name('SG-01')), findsOneWidget);

    container.read(query.notifier).value = 'SG';
    Navigator.of(tester.element(find.byType(ProxiesView))).pop();
    await tester.pumpAndSettle();

    expect(find.byType(ProxiesView), findsNothing);
    expect(container.read(query), 'HK');
  });

  for (final (type, desktop, searching, mobile) in [
    (ProxiesType.list, ['Close', 'Search'], ['Cancel'], ['Close']),
    (
      ProxiesType.tab,
      ['Search', 'Delay test', 'Close'],
      ['Delay test', 'Cancel'],
      ['Close', 'Delay test'],
    ),
  ]) {
    testWidgets('the sheet bar of the ${type.name} layout keeps search and '
        'the delay test beside close', (tester) async {
      container
          .read(proxiesStyleSettingProvider.notifier)
          .update((state) => state.copyWith(type: type));
      container.read(groupsProvider.notifier).value = [
        _group('Auto', ['HK-01', 'SG-01']),
      ];
      Iterable<String?> barButtons() => tester
          .widgetList<AppBarActionButton>(
            inSheet(find.byType(AppBarActionButton).hitTestable()),
          )
          .map((button) => button.data.tooltip);

      await pumpCard(tester);
      await tester.tap(name('Auto').first);
      await tester.pumpAndSettle();
      expect(barButtons(), unorderedEquals(desktop));
      await tester.tap(inSheet(findTooltip('Search')));
      await tester.pumpAndSettle();
      expect(barButtons(), unorderedEquals(searching));
      await tester.tap(inSheet(findTooltip('Cancel')));
      await tester.pumpAndSettle();

      Navigator.of(tester.element(find.byType(ProxiesView))).pop();
      await tester.pumpAndSettle();
      await pumpCard(
        tester,
        density: DashboardDensity.mobile,
        size: const Size(400, 860),
      );
      await tester.tap(find.byType(DashboardCardHeader).first);
      await tester.pumpAndSettle();
      expect(barButtons(), mobile);
      expect(inSheet(find.byType(SearchField)), findsOneWidget);
    });
  }

  testWidgets('the list in a bottom sheet starts below the sheet bar', (
    tester,
  ) async {
    container.read(groupsProvider.notifier).value = [
      _group('Auto', ['HK-01']),
      _group('Media', ['JP-01']),
    ];
    container.listen(proxiesStyleSettingProvider, (_, _) {});
    container
        .read(proxiesStyleSettingProvider.notifier)
        .update((state) => state.copyWith(type: ProxiesType.list));
    await pumpCard(
      tester,
      density: DashboardDensity.mobile,
      size: const Size(400, 860),
    );
    await tester.tap(find.byType(DashboardCardHeader).first);
    await tester.pumpAndSettle();

    final barBottom = tester.getRect(inSheet(find.byType(AppBar))).bottom;
    expect(
      tester.getRect(inSheet(name('Auto'))).top,
      greaterThanOrEqualTo(barBottom),
    );
  });

  testWidgets('long names never overflow a tile', (tester) async {
    container.read(groupsProvider.notifier).value = [
      _group('Streaming-Services-Regional-Unlock-Fallback', [
        'VPS-HongKong-Premium-Dedicated-Line-01-Backup-Route',
      ], now: 'VPS-HongKong-Premium-Dedicated-Line-01-Backup-Route'),
    ];
    await pumpCard(tester);
    expect(tester.takeException(), isNull);

    await pumpCard(tester, density: DashboardDensity.mobile);
    expect(tester.takeException(), isNull);
  });
}
