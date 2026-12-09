import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/service_probe.dart'
    show directOutbound, routedOutbound;
import 'package:fl_clash/core/controller.dart';
import 'package:fl_clash/core/interface.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/ip_quality.dart';
import 'package:fl_clash/providers/outbound_ip.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/providers/routed_probe.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/widgets/current_outbound.dart';
import 'package:fl_clash/widgets/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/test_app.dart';

const _ip = '203.0.113.9';

const _profile = Profile(id: 1, autoUpdateDuration: Duration.zero);

const _residential = IpQuality(
  ip: _ip,
  source: IpQualitySource.ipLocate,
  type: IpType.residential,
  organization: 'Example Broadband',
  asn: 64500,
);

const _stopRed = Color(0xFFD7000F);

class _MockCore extends Mock implements CoreHandlerInterface {}

class _RecordingSetupAction extends SetupAction {
  final requests = <bool>[];

  @override
  Future<bool> setRunning(bool running, {bool initialize = false}) {
    requests.add(running);
    ref.read(runTimeProvider.notifier).value = running ? 1 : null;
    return Future.value(true);
  }
}

class _Ips extends OutboundIpProbe {
  @override
  RoutedProbeState<String, IpInfo> build() => const RoutedProbeState({
    routedOutbound: ProbeEntry(
      phase: ProbePhase.fresh,
      value: IpInfo(ip: _ip, countryCode: 'GB'),
    ),
  });

  @override
  void watch(String target) {}

  @override
  void unwatch(String target) {}
}

OutboundIpResult _address({int coreEpoch = 1}) => OutboundIpResult(
  url: 'https://www.cloudflare.com/cdn-cgi/trace',
  body: 'ip=$_ip\nloc=GB\n',
  coreEpoch: coreEpoch,
  routeVersion: 1,
);

Widget _card({DashboardDensity density = DashboardDensity.standard}) {
  final width = density.isDesktop ? 1200.0 : 350.0;
  return Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: DashboardDensityScope(
          density: density,
          scale: 1,
          grid: SwissGrid.of(density.isDesktop ? width + 128 : width + 40),
          child: const CurrentOutboundCard(),
        ),
      ),
    ),
  );
}

Widget _app(
  Future<IpQuality> Function(Ref ref, String ip) quality, {
  DashboardDensity density = DashboardDensity.standard,
  bool running = true,
  CoreStatus core = CoreStatus.connected,
  String? error,
}) {
  return TestApp(
    locale: const Locale('en'),
    overrides: [
      profilesProvider.overrideWithValue(const [_profile]),
      suspendProvider.overrideWithValue(false),
      coreStatusProvider.overrideWithBuild((_, _) => core),
      coreErrorMessageProvider.overrideWithBuild((_, _) => error),
      runTimeProvider.overrideWithBuild((_, _) => running ? 1 : null),
      outboundIpProbeProvider.overrideWith(_Ips.new),
      ipQualityProvider.overrideWith(quality),
    ],
    child: _card(density: density),
  );
}

Widget _probingApp(CoreHandlerInterface core) {
  when(() => core.watchRoute(any())).thenAnswer((_) async => null);
  return TestApp(
    locale: const Locale('en'),
    overrides: [
      profilesProvider.overrideWithValue(const [_profile]),
      coreStatusProvider.overrideWithBuild((_, _) => CoreStatus.connected),
      routeTrackerProvider.overrideWithBuild(
        (ref, _) => RouteState(
          coreEpoch: 1,
          routeVersion: 1,
          hostEpoch: 1,
          proxied: ref.watch(isStartProvider),
          synced: true,
          live: true,
        ),
      ),
      coreHandlerProvider.overrideWithValue(CoreController.scoped(core)),
      ipQualityProvider.overrideWith((_, _) async => _residential),
    ],
    child: _card(),
  );
}

void _useTallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Color? _colorOf(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style?.color;

void main() {
  setUpAll(() => registerFallbackValue(const OutboundIpParams(timeout: 0)));

  group('the exit', () {
    testWidgets('leads with its region over its address, quality and '
        'organization', (tester) async {
      _useTallView(tester);
      await tester.pumpWidget(_app((_, _) async => _residential));
      await tester.pump();

      expect(find.text('Exit'), findsOneWidget);
      expect(find.text('United Kingdom'), findsOneWidget);
      expect(find.text(_ip), findsOneWidget);
      expect(find.text('Good · Residential'), findsOneWidget);
      expect(find.text('Example Broadband'), findsOneWidget);
      expect(find.byType(DashboardStartButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a risky one shows its quality in the warning red', (
      tester,
    ) async {
      _useTallView(tester);
      await tester.pumpWidget(
        _app((_, _) async => _residential.copyWith(isTor: true)),
      );
      await tester.pump();

      expect(_colorOf(tester, 'Risky · Residential'), _stopRed);
    });

    testWidgets('names its network by ASN when the organization is unknown', (
      tester,
    ) async {
      _useTallView(tester);
      await tester.pumpWidget(
        _app((_, _) async => _residential.copyWith(organization: null)),
      );
      await tester.pump();

      expect(find.text('AS64500'), findsOneWidget);
    });

    testWidgets('fits a phone, with the run time and no start square', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app((_, _) async => _residential, density: DashboardDensity.mobile),
      );
      await tester.pump();

      expect(find.text('United Kingdom'), findsOneWidget);
      expect(find.text(_ip), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      expect(find.text('Run time'), findsOneWidget);
      expect(find.byType(DashboardStartButton), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('opens its details from the address', (tester) async {
      _useTallView(tester);
      await tester.pumpWidget(_app((_, _) async => _residential));
      await tester.pump();

      await tester.tap(find.text('Example Broadband'));
      await tester.pumpAndSettle();
      expect(find.text('iplocate.io'), findsNothing);

      await tester.tap(find.text(_ip));
      await tester.pumpAndSettle();
      expect(find.text('iplocate.io'), findsOneWidget);
    });

    testWidgets('is masked once hidden', (tester) async {
      _useTallView(tester);
      await tester.pumpWidget(_app((_, _) async => _residential));
      await tester.pump();

      await tester.tap(find.byTooltip('Outbound IP details'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Hide IP'),
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hide IP'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(CurrentOutboundCard),
          matching: find.text('*****'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(CurrentOutboundCard),
          matching: find.text(_ip),
        ),
        findsNothing,
      );
    });

    testWidgets('a stopped proxy says its traffic goes out directly', (
      tester,
    ) async {
      _useTallView(tester);
      await tester.pumpWidget(
        _app((_, _) async => _residential, running: false),
      );
      await tester.pump();

      expect(find.text('Not connected'), findsOneWidget);
      expect(
        find.text('Traffic goes out directly, not through a proxy'),
        findsOneWidget,
      );
      expect(find.text(_ip), findsNothing);
      expect(find.text('—'), findsNWidgets(3));
    });

    testWidgets('a Core that quit is named in red over the retry', (
      tester,
    ) async {
      _useTallView(tester);
      await tester.pumpWidget(
        _app(
          (_, _) async => _residential,
          core: CoreStatus.disconnected,
          error: 'Cannot bind the Core communication pipe.',
        ),
      );
      await tester.pump();

      expect(_colorOf(tester, 'Core failed'), _stopRed);
      final message = find.text('Cannot bind the Core communication pipe.');
      expect(message, findsOneWidget);
      expect(tester.widget<Text>(message).maxLines, isNull);
      expect(find.text('Retry'), findsOneWidget);
    });

    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(
          tester.element(find.byType(CurrentOutboundCard)),
        );

    void start(WidgetTester tester) {
      containerOf(tester).read(runTimeProvider.notifier).value = 1;
    }

    ProbePhase phaseOf(WidgetTester tester) => containerOf(
      tester,
    ).read(outboundIpProbeProvider).entryOf(routedOutbound).phase;

    testWidgets('that fails as the proxy starts shows as checking', (
      tester,
    ) async {
      _useTallView(tester);
      final core = _MockCore();
      var epoch = 1;
      when(() => core.outboundIp(any())).thenAnswer((invocation) async {
        final params =
            invocation.positionalArguments.single as OutboundIpParams;
        final failing = params.proxyName != directOutbound && epoch == 1;
        return failing ? null : _address(coreEpoch: epoch);
      });
      await tester.pumpWidget(_probingApp(core));
      await tester.pump();
      await tester.pump(commonDuration);

      start(tester);
      await tester.pump();
      await tester.pump(probeSettleDuration);
      expect(phaseOf(tester), ProbePhase.failed);
      expect(find.text('Check failed'), findsNothing);
      expect(find.byType(SkeletonText), findsOneWidget);

      epoch = 2;
      containerOf(tester)
          .read(routeTrackerProvider.notifier)
          .applySnapshot(const RouteSnapshot(coreEpoch: 2, routeVersion: 1));
      await tester.pump(probeSettleDuration);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text(_ip), findsOneWidget);
      expect(find.byType(SkeletonText), findsNothing);
    });

    testWidgets('that fails past the start is shown, then checked again', (
      tester,
    ) async {
      _useTallView(tester);
      final core = _MockCore();
      final asked = <String>[];
      when(() => core.outboundIp(any())).thenAnswer((invocation) async {
        final params =
            invocation.positionalArguments.single as OutboundIpParams;
        asked.add(params.proxyName);
        return params.proxyName == directOutbound ? _address() : null;
      });
      await tester.pumpWidget(_probingApp(core));
      await tester.pump();
      await tester.pump(commonDuration);

      start(tester);
      await tester.pump();
      await tester.pump(probeSettleDuration);
      expect(phaseOf(tester), ProbePhase.failed);
      expect(find.text('Check failed'), findsNothing);

      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Check failed'), findsOneWidget);
      final before = asked.length;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      expect(asked.length, before + 1);
      expect(asked.last, routedOutbound);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Check failed'), findsOneWidget);
    });
  });

  group('the start button', () {
    late ProviderContainer container;

    ProviderContainer containerWith({
      List<Profile> profiles = const [_profile],
      bool suspended = false,
      CoreStatus core = CoreStatus.connected,
    }) => ProviderContainer(
      overrides: [
        initProvider.overrideWithBuild((_, _) => true),
        profilesProvider.overrideWithValue(profiles),
        coreStatusProvider.overrideWithBuild((_, _) => core),
        outboundIpProbeProvider.overrideWith(_Ips.new),
        ipQualityProvider.overrideWith((_, _) async => _residential),
        setupActionProvider.overrideWith(_RecordingSetupAction.new),
        suspendProvider.overrideWithValue(suspended),
      ],
    );

    tearDown(() => container.dispose());

    Future<void> pumpCard(WidgetTester tester) async {
      _useTallView(tester);
      globalState.container = container;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: TestApp(locale: const Locale('en'), child: _card()),
        ),
      );
      await tester.pump();
    }

    Finder press() => find.descendant(
      of: find.byType(DashboardStartButton),
      matching: find.byType(InkResponse),
    );

    Color? fillOf(WidgetTester tester) {
      final block = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(DashboardStartButton),
          matching: find.byType(AnimatedContainer),
        ),
      );
      return (block.decoration! as ShapeDecoration).color;
    }

    testWidgets('dispatches each toggle through the shared running state', (
      tester,
    ) async {
      container = containerWith();
      container.read(runTimeProvider.notifier).value = 1;
      await pumpCard(tester);
      final action =
          container.read(setupActionProvider.notifier) as _RecordingSetupAction;

      await tester.tap(press());
      expect(action.requests, [false]);
      expect(container.read(isStartProvider), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Start'), findsOneWidget);

      await tester.tap(press());
      expect(action.requests, [false, true]);
      await tester.pumpAndSettle();
      expect(find.text('Stop'), findsOneWidget);
    });

    testWidgets('is the one red square while running, in white type', (
      tester,
    ) async {
      container = containerWith();
      container.read(runTimeProvider.notifier).value = 1;
      await pumpCard(tester);
      await tester.pumpAndSettle();

      final rect = tester.getRect(find.byType(DashboardStartButton));
      expect(rect.width, closeTo(rect.height, 0.01));
      expect(fillOf(tester), _stopRed);
      expect(_colorOf(tester, 'Stop'), Colors.white);
    });

    testWidgets('stays a red stop while a suspended tunnel waits', (
      tester,
    ) async {
      container = containerWith(suspended: true);
      container.read(runTimeProvider.notifier).value = 1;
      await pumpCard(tester);
      await tester.pumpAndSettle();

      expect(find.text('Stop'), findsOneWidget);
      expect(fillOf(tester), _stopRed);
      expect(
        find.text('The network dropped. Proxying resumes once it is back.'),
        findsOneWidget,
      );
    });

    testWidgets('outlines itself and waits while the Core starts', (
      tester,
    ) async {
      container = containerWith(core: CoreStatus.connecting);
      await pumpCard(tester);

      expect(find.text('Wait'), findsOneWidget);
      expect(tester.widget<InkResponse>(press()).onTap, isNull);
    });

    testWidgets('is off without a profile', (tester) async {
      container = containerWith(profiles: const []);
      await pumpCard(tester);

      expect(find.text('No profile'), findsOneWidget);
      expect(tester.widget<InkResponse>(press()).onTap, isNull);
      expect(tester.takeException(), isNull);
    });
  });
}
