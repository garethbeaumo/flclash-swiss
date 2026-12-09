import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/layout.dart';
import 'package:fl_clash/views/dashboard/widgets/card.dart';
import 'package:fl_clash/views/dashboard/widgets/outbound_mode.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_profiles.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [profilesProvider.overrideWith(TestProfiles.new)],
    );
    globalState.container = container;
  });

  tearDown(() => container.dispose());

  Future<void> pump(
    WidgetTester tester, {
    double width = 600,
    double textScale = 1,
    bool glass = false,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: TestApp(
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: textScale,
                  maxScaleFactor: textScale,
                  child: LiquidGlassScope(
                    enabled: glass,
                    child: DashboardDensityScope(
                      density: DashboardDensity.standard,
                      scale: textScale,
                      child: const OutboundModeCard(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder buttonOf(Mode mode) => find
      .ancestor(of: find.text(mode.label), matching: find.byType(InkWell))
      .first;

  Color? fillOf(WidgetTester tester, Mode mode) => tester
      .widget<Material>(
        find
            .ancestor(of: buttonOf(mode), matching: find.byType(Material))
            .first,
      )
      .color;

  testWidgets('three equal rectangular segments share an ink frame', (
    tester,
  ) async {
    await pump(tester);
    final sizes = [
      for (final mode in Mode.values) tester.getSize(buttonOf(mode)),
    ];
    expect(sizes.map((size) => size.width).toSet(), hasLength(1));
    expect(sizes.first.height, 48);
    expect(find.byType(GlyphIcon), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a mode selects through the shared setting and fills in ink', (
    tester,
  ) async {
    await pump(tester);
    final ink = Theme.of(
      tester.element(buttonOf(Mode.rule)),
    ).colorScheme.onSurface;
    expect(fillOf(tester, Mode.rule), ink);
    await tester.tap(buttonOf(Mode.direct));
    await tester.pumpAndSettle();
    expect(container.read(patchClashConfigProvider).mode, Mode.direct);
    expect(fillOf(tester, Mode.direct), ink);
    expect(fillOf(tester, Mode.rule), Colors.transparent);
  });

  testWidgets('glass settings preserve the flat segmented control', (
    tester,
  ) async {
    await pump(tester, glass: true);
    expect(find.byType(LiquidGlass), findsNothing);
    expect(tester.getSize(find.byType(DashboardSegmented<Mode>)).height, 52);
  });

  testWidgets('large text in a narrow window fits every segment', (
    tester,
  ) async {
    await pump(tester, width: 320, textScale: 1.4);
    for (final mode in Mode.values) {
      expect(buttonOf(mode), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
