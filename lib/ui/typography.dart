import 'package:material_ui/material_ui.dart';

/// The Dynamic Type sizes, with extra leading for CJK's full-height glyphs.
enum AppTextStyle {
  display(40, 44, emphasizedWeight: FontWeight.w700),
  largeTitle(34, 41, emphasizedWeight: FontWeight.w700),
  title1(28, 34, emphasizedWeight: FontWeight.w700),
  pageTitle(24, 30, weight: FontWeight.w600, emphasizedWeight: FontWeight.w700),
  title2(22, 28, emphasizedWeight: FontWeight.w700),
  title3(20, 25),
  headline(17, 22, weight: FontWeight.w600),
  body(17, 22),
  callout(16, 21),
  subheadline(15, 20),
  footnote(13, 18),
  caption1(12, 16),
  caption2(11, 13);

  const AppTextStyle(
    this.size,
    this.leading, {
    this.weight = FontWeight.w400,
    this.emphasizedWeight = FontWeight.w600,
  });

  final double size;
  final double leading;
  final FontWeight weight;
  final FontWeight emphasizedWeight;

  double leadingOf(BuildContext context) =>
      _leadingFor(Localizations.maybeLocaleOf(context));

  double _leadingFor(Locale? locale) {
    if (!const {'zh', 'ja', 'ko'}.contains(locale?.languageCode)) {
      return leading;
    }
    return switch (this) {
      display => 48,
      largeTitle => 44,
      title1 => 36,
      pageTitle => 32,
      title2 => 30,
      title3 => 28,
      headline => 24,
      body => 26,
      callout => 24,
      subheadline => 22,
      footnote => 20,
      caption1 => 18,
      caption2 => 16,
    };
  }

  TextStyle of(BuildContext context, {bool emphasized = false}) => _apply(
    _slotOf(Theme.of(context).textTheme)!,
    emphasized: emphasized,
    locale: Localizations.maybeLocaleOf(context),
  );

  /// For text sized to the shape it marks, such as a letter in an icon.
  static TextStyle custom(
    BuildContext context, {
    required double size,
    required double leading,
    FontWeight weight = FontWeight.w400,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final base = size < title3.size
        ? textTheme.bodyLarge
        : textTheme.titleLarge;
    return base!.copyWith(
      fontSize: size,
      height: leading / size,
      fontWeight: weight,
      letterSpacing: 0,
    );
  }

  // Typography.blackCupertino draws these slots with SF Pro Display and the
  // rest with SF Pro Text, which Apple switches between at 20 pt.
  TextStyle? _slotOf(TextTheme theme) => switch (this) {
    display || largeTitle => theme.headlineLarge,
    title1 => theme.headlineMedium,
    pageTitle || title2 => theme.headlineSmall,
    title3 => theme.titleLarge,
    headline => theme.titleMedium,
    body || callout => theme.bodyLarge,
    subheadline => theme.bodyMedium,
    footnote => theme.bodySmall,
    caption1 => theme.labelMedium,
    caption2 => theme.labelSmall,
  };

  TextStyle _apply(
    TextStyle base, {
    required bool emphasized,
    Locale? locale,
  }) => base.copyWith(
    fontSize: size,
    height: _leadingFor(locale) / size,
    fontWeight: emphasized ? emphasizedWeight : weight,
    letterSpacing: 0,
  );

  TextStyle? _on(TextStyle? base, {bool emphasized = false, Locale? locale}) =>
      base == null
      ? null
      : _apply(base, emphasized: emphasized, locale: locale);
}

extension AppTypographyThemeExt on ThemeData {
  ThemeData get withAppTypography => withAppTypographyFor(null);

  ThemeData withAppTypographyFor(Locale? locale) => copyWith(
    textTheme: _onAppScale(textTheme, locale),
    primaryTextTheme: _onAppScale(primaryTextTheme, locale),
  );
}

TextTheme _onAppScale(TextTheme theme, Locale? locale) => theme.copyWith(
  displayLarge: AppTextStyle.largeTitle._on(theme.displayLarge, locale: locale),
  displayMedium: AppTextStyle.largeTitle._on(
    theme.displayMedium,
    locale: locale,
  ),
  displaySmall: AppTextStyle.largeTitle._on(theme.displaySmall, locale: locale),
  headlineLarge: AppTextStyle.largeTitle._on(
    theme.headlineLarge,
    locale: locale,
  ),
  headlineMedium: AppTextStyle.title1._on(theme.headlineMedium, locale: locale),
  headlineSmall: AppTextStyle.title2._on(theme.headlineSmall, locale: locale),
  titleLarge: AppTextStyle.title3._on(theme.titleLarge, locale: locale),
  titleMedium: AppTextStyle.headline._on(theme.titleMedium, locale: locale),
  titleSmall: AppTextStyle.subheadline._on(
    theme.titleSmall,
    emphasized: true,
    locale: locale,
  ),
  bodyLarge: AppTextStyle.body._on(theme.bodyLarge, locale: locale),
  bodyMedium: AppTextStyle.subheadline._on(theme.bodyMedium, locale: locale),
  bodySmall: AppTextStyle.footnote._on(theme.bodySmall, locale: locale),
  labelLarge: AppTextStyle.subheadline._on(
    theme.labelLarge,
    emphasized: true,
    locale: locale,
  ),
  labelMedium: AppTextStyle.caption1._on(
    theme.labelMedium,
    emphasized: true,
    locale: locale,
  ),
  labelSmall: AppTextStyle.caption2._on(
    theme.labelSmall,
    emphasized: true,
    locale: locale,
  ),
);
