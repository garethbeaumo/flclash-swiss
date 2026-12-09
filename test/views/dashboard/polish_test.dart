import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/service_probe.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/dashboard.dart';
import 'package:fl_clash/views/dashboard/widgets/current_outbound.dart';
import 'package:fl_clash/views/dashboard/widgets/connection_stats.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:fl_clash/views/dashboard/widgets/traffic.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

const _ip = '203.0.113.42';

class _Core extends Mock implements CoreHandlerInterface {}

class _Ips extends OutboundIpProbe {
  @override
  RoutedProbeState<String, IpInfo> build() => const RoutedProbeState({
    routedOutbound: ProbeEntry(
      phase: ProbePhase.fresh,
      value: IpInfo(ip: _ip, countryCode: 'JP'),
    ),
  });

  @override
  void watch(String target) {}

  @override
  void unwatch(String target) {}
}

void main() {
  late ProviderContainer container;

  setUp(() {
    final core = _Core();
    when(() => core.watchRoute(any())).thenAnswer((_) async => null);
    when(() => core.getConnectionCount()).thenAnswer((_) async => 0);
    when(() => core.getMemoryStats()).thenAnswer((_) async => null);
    container = ProviderContainer(
      overrides: [
        coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
        coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
        profilesProvider.overrideWith(
          () => TestProfiles(const [
            Profile(id: 1, autoUpdateDuration: Duration.zero),
          ]),
        ),
        runTimeProvider.overrideWithBuild((_, _) => 3721000),
        suspendProvider.overrideWithValue(false),
        groupsProvider.overrideWithBuild(
          (_, _) => const [
            Group(
              type: GroupType.Selector,
              name: 'Outbound',
              now: 'Tokyo 01',
              hidden: false,
              all: [Proxy(name: 'Tokyo 01', type: 'ss')],
            ),
          ],
        ),
        outboundIpProbeProvider.overrideWith(_Ips.new),
        ipQualityProvider.overrideWith(
          (_, ip) async => IpQuality(
            ip: ip,
            source: IpQualitySource.ipLocate,
            type: IpType.residential,
            organization: 'An organization with a long descriptive name',
          ),
        ),
        trafficsProvider.overrideWithBuild(
          (_, _) => FixedList(
            60,
            list: const [
              Traffic(up: 1024, down: 2097152),
              Traffic(up: 2048, down: 3145728),
            ],
          ),
        ),
      ],
    );
    globalState.container = container;
  });

  tearDown(() => container.dispose());

  Future<void> pumpDashboard(
    WidgetTester tester,
    Size size, {
    double textScale = 1,
    Locale locale = const Locale('en'),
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
        child: TestApp(
          locale: locale,
          child: const DashboardView(platform: SupportPlatform.Windows),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> teardown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('desktop sparklines do not cross figures or totals', (
    tester,
  ) async {
    for (final size in const [Size(1280, 900), Size(800, 900)]) {
      await pumpDashboard(tester, size);
      for (final element in find.byType(SpeedCard).evaluate()) {
        final card = find.byWidget(element.widget);
        final chart = tester.getRect(
          find.descendant(of: card, matching: find.byType(LineChart)),
        );
        final figure = tester.getRect(
          find.descendant(of: card, matching: find.byType(DashboardFigure)),
        );
        expect(chart.top, greaterThanOrEqualTo(figure.bottom + 16));
        final total = tester.getRect(
          find.descendant(
            of: card,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Text &&
                  (widget.data?.startsWith('Total ') ?? false),
            ),
          ),
        );
        expect(total.top, greaterThanOrEqualTo(chart.bottom + 8));
      }
      expect(tester.takeException(), isNull);
    }
    await teardown(tester);
  });

  testWidgets('three exit facts share their row in desktop and narrow views', (
    tester,
  ) async {
    Finder label(String text) => find.descendant(
      of: find.byType(CurrentOutboundCard),
      matching: find.text(text),
    );
    for (final width in [1280.0, 700.0, 375.0]) {
      await pumpDashboard(tester, Size(width, 900));
      final texts = [
        'Outbound IP',
        'Quality',
        width < 640 ? 'Run time' : 'Organization',
      ];
      final tops = [
        for (final text in texts) tester.getTopLeft(label(text)).dy,
      ];
      expect(tops.toSet(), hasLength(1));
      expect(tester.takeException(), isNull);
    }
    await teardown(tester);
  });

  testWidgets('long exit details fit narrow windows and enlarged text', (
    tester,
  ) async {
    for (final size in const [
      Size(640, 900),
      Size(800, 900),
      Size(1280, 900),
      Size(915, 412),
    ]) {
      for (final locale in const [Locale('en'), Locale('zh', 'CN')]) {
        for (final scale in [1.0, 1.4]) {
          await pumpDashboard(tester, size, textScale: scale, locale: locale);
          expect(
            tester.takeException(),
            isNull,
            reason: '$size x$scale $locale',
          );
        }
      }
    }
    await teardown(tester);
  });

  testWidgets('the prominent start action fits enlarged Chinese text', (
    tester,
  ) async {
    for (final size in const [
      Size(375, 812),
      Size(800, 900),
      Size(1280, 900),
    ]) {
      for (final scale in [1.0, 1.4]) {
        await pumpDashboard(
          tester,
          size,
          textScale: scale,
          locale: const Locale('zh', 'CN'),
        );
        final stop = find.text('停止');
        final block = find.ancestor(
          of: stop,
          matching: find.byType(AnimatedContainer),
        );
        final bounds = tester.getRect(block);
        final paragraph = tester.renderObject<RenderParagraph>(stop);
        expect(paragraph.didExceedMaxLines, isFalse);
        expect(bounds.height, greaterThanOrEqualTo(48));
        expect(bounds.contains(tester.getCenter(stop)), isTrue);
        expect(tester.takeException(), isNull);
      }
    }
    await teardown(tester);
  });

  testWidgets('speed figures and their units keep a common baseline', (
    tester,
  ) async {
    double baseline(Finder finder) {
      final paragraph = tester.renderObject<RenderParagraph>(finder);
      return tester.getTopLeft(finder).dy +
          paragraph.getDryBaseline(
            paragraph.constraints,
            TextBaseline.alphabetic,
          )!;
    }

    for (final width in [1440.0, 960.0, 700.0]) {
      await pumpDashboard(tester, Size(width, 1120));
      final figures = find.descendant(
        of: find.byType(SpeedCard),
        matching: find.byType(DashboardFigure),
      );
      expect(figures, findsNWidgets(2));
      final values = <double>[];
      for (var index = 0; index < 2; index++) {
        final texts = find.descendant(
          of: figures.at(index),
          matching: find.byType(Text),
        );
        expect(baseline(texts.first), closeTo(baseline(texts.last), 0.1));
        values.add(baseline(texts.first));
      }
      expect(values.first, closeTo(values.last, 0.1));
      expect(find.byType(ConnectionStatsCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await teardown(tester);
  });
}
