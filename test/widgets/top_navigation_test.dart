import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

const _labels = ['Dashboard', 'Proxies', 'Profiles', 'Connections', 'Settings'];

const _glyphs = [
  AppGlyphs.dashboard,
  AppGlyphs.proxies,
  AppGlyphs.profiles,
  AppGlyphs.connections,
  AppGlyphs.tools,
];

Widget _app(Widget child, {Locale? locale}) => TestApp(
  locale: locale,
  theme: ThemeData().withAppShapes.withAppSurfaces.withAppTypography,
  child: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

void main() {
  testWidgets('window controls meet the right edge of a wide top bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const controls = ValueKey('window-controls');
    await tester.pumpWidget(
      _app(
        NavigationTopBar(
          title: 'FlClash',
          labels: _labels,
          glyphs: _glyphs,
          selectedIndex: 0,
          onSelected: (_) {},
          trailing: const SizedBox(key: controls, width: 184, height: 44),
        ),
      ),
    );
    final rect = tester.getRect(find.byKey(controls));
    expect(rect.right, 1440);
    expect(rect.top, 0);
    expect(
      tester.getRect(find.bySemanticsLabel('Dashboard')).left,
      closeTo(398, 0.01),
    );
  });

  testWidgets('destinations expose their names, selection and tap action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      int? selected;
      await tester.pumpWidget(
        _app(
          NavigationTopBar(
            title: 'FlClash',
            labels: _labels,
            glyphs: _glyphs,
            selectedIndex: 0,
            onSelected: (index) => selected = index,
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.getSemantics(find.bySemanticsLabel('Dashboard')),
        matchesSemantics(
          label: 'Dashboard',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      final proxies = tester.getSemantics(find.bySemanticsLabel('Proxies'));
      expect(proxies.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      proxies.owner!.performAction(proxies.id, SemanticsAction.tap);
      expect(selected, 1);

      await tester.tap(find.bySemanticsLabel('Profiles'));
      expect(selected, 2);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('window gestures leave navigation taps immediate', (
    tester,
  ) async {
    int? selected;
    var drags = 0;
    var doubles = 0;
    await tester.pumpWidget(
      _app(
        NavigationTopBar(
          title: 'FlClash',
          labels: _labels,
          glyphs: _glyphs,
          selectedIndex: 0,
          onSelected: (index) => selected = index,
          onDragStart: () => drags++,
          onDoubleTap: () => doubles++,
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Proxies'));
    expect(selected, 1);
    expect(doubles, 0);
    await tester.timedDragFrom(
      const Offset(700, 36),
      const Offset(24, 24),
      const Duration(milliseconds: 100),
    );
    expect(drags, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard focus is visible and activates a destination', (
    tester,
  ) async {
    final selected = <int>[];
    await tester.pumpWidget(
      _app(
        NavigationTopBar(
          title: 'FlClash',
          labels: _labels,
          glyphs: _glyphs,
          selectedIndex: 0,
          onSelected: selected.add,
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).any((box) {
        final decoration = box.decoration;
        return decoration is ShapeDecoration &&
            decoration.shape is OutlinedBorder &&
            (decoration.shape as OutlinedBorder).side.width > 0;
      }),
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(selected, [0, 1]);
  });

  testWidgets('an offscreen selection scrolls into a narrow top bar', (
    tester,
  ) async {
    final selection = ValueNotifier(0);
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 480,
          child: ValueListenableBuilder<int>(
            valueListenable: selection,
            builder: (context, index, _) => NavigationTopBar(
              title: 'FlClash',
              labels: _labels,
              glyphs: _glyphs,
              selectedIndex: index,
              onSelected: (value) => selection.value = value,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    selection.value = _labels.length - 1;
    await tester.pump();
    await tester.pump();

    final viewport = tester.getRect(find.byType(SingleChildScrollView));
    final selected = tester.getRect(find.bySemanticsLabel('Settings'));
    expect(selected.left, greaterThanOrEqualTo(viewport.left));
    expect(selected.right, lessThanOrEqualTo(viewport.right));
    expect(tester.takeException(), isNull);

    selection.value = 0;
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel('Dashboard').hitTestable(), findsOneWidget);
  });

  testWidgets('resizing keeps the selected destination in view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(
        NavigationTopBar(
          title: 'FlClash',
          labels: _labels,
          glyphs: _glyphs,
          selectedIndex: 4,
          onSelected: (_) {},
        ),
      ),
    );
    await tester.pump();
    tester.view.physicalSize = const Size(600, 900);
    await tester.pump();
    await tester.pump();

    final viewport = tester.getRect(find.byType(SingleChildScrollView));
    final selected = tester.getRect(find.bySemanticsLabel('Settings'));
    expect(selected.left, greaterThanOrEqualTo(viewport.left));
    expect(selected.right, lessThanOrEqualTo(viewport.right));
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone targets stay clear of the safe area with larger text', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      int? selected;
      await tester.pumpWidget(
        _app(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(375, 812),
              padding: EdgeInsets.only(bottom: 34),
              textScaler: TextScaler.linear(1.4),
              disableAnimations: true,
            ),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: NavigationBottomBar(
                labels: const ['仪表盘', '代理', '配置', '连接', '更多'],
                glyphs: _glyphs,
                selectedIndex: 1,
                onSelected: (index) => selected = index,
              ),
            ),
          ),
          locale: const Locale('zh', 'CN'),
        ),
      );

      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.byType(RichText),
      )) {
        expect(paragraph.didExceedMaxLines, isFalse);
      }
      for (final element in find.byType(InkWell).evaluate()) {
        final rect = tester.getRect(find.byWidget(element.widget));
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
        expect(rect.bottom, lessThanOrEqualTo(812 - 34));
      }
      expect(
        tester.getSemantics(find.bySemanticsLabel('代理')),
        matchesSemantics(
          label: '代理',
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          hasTapAction: true,
        ),
      );
      await tester.tap(find.bySemanticsLabel('配置'));
      expect(selected, 2);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
}
