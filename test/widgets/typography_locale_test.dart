import 'package:fl_clash/ui/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('CJK leading matches Material text and measured label boxes', (
    tester,
  ) async {
    for (final locale in const [
      Locale('en'),
      Locale('zh', 'CN'),
      Locale('ja'),
    ]) {
      final theme = ThemeData().withAppTypographyFor(locale);
      await tester.pumpWidget(
        TestApp(
          locale: locale,
          theme: theme,
          child: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  Text(
                    '运行中 / Running',
                    style: AppTextStyle.footnote.of(context),
                  ),
                  Text('中文说明文字 English', style: AppTextStyle.body.of(context)),
                  SizedBox(
                    height: AppTextStyle.footnote.leadingOf(context),
                    child: Text('状态', style: AppTextStyle.footnote.of(context)),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final body = tester.widget<Text>(find.text('中文说明文字 English')).style!;
      final label = tester.widget<Text>(find.text('状态')).style!;
      final expectedBodyHeight = locale.languageCode == 'en' ? 22.0 : 26.0;
      final expectedLabelHeight = locale.languageCode == 'en' ? 18.0 : 20.0;
      expect(body.fontSize! * body.height!, expectedBodyHeight);
      expect(label.fontSize! * label.height!, expectedLabelHeight);
      expect(theme.textTheme.bodyLarge!.height, body.height);
      expect(tester.getSize(find.text('状态')).height, expectedLabelHeight);
      expect(tester.takeException(), isNull);
    }
  });
}
