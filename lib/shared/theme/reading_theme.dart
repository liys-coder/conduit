part of 'theme_extensions.dart';

class ReadingTheme extends ThemeExtension<ReadingTheme> {
  const ReadingTheme(this.appearance);
  final ChatAppearance appearance;

  @override
  ReadingTheme copyWith({ChatAppearance? appearance}) =>
      ReadingTheme(appearance ?? this.appearance);

  @override
  ReadingTheme lerp(ReadingTheme? other, double t) =>
      t < .5 ? this : other ?? this;

  static ThemeData apply(ThemeData theme, ChatAppearance appearance) {
    final family = appearance.font?.family;
    return theme.copyWith(
      textTheme: family == null
          ? theme.textTheme
          : theme.textTheme.apply(fontFamily: family),
      primaryTextTheme: family == null
          ? theme.primaryTextTheme
          : theme.primaryTextTheme.apply(fontFamily: family),
      extensions: [...theme.extensions.values, ReadingTheme(appearance)],
    );
  }
}

extension ChatReadingContext on BuildContext {
  ChatAppearance get chatAppearance =>
      Theme.of(this).extension<ReadingTheme>()?.appearance ??
      const ChatAppearance();

  TextStyle chatStyle(ChatMetric role) {
    final reading = chatAppearance;
    return AppTypography.chatMessageStyle.copyWith(
      fontFamily: reading.font?.family,
      fontSize: reading[role],
    );
  }
}

/// Product theme and platform fallbacks for widgets outside the app shell.
extension ConduitThemeContext on BuildContext {
  ConduitThemeExtension get conduitTheme {
    final theme = Theme.of(this);
    final extension = theme.extension<ConduitThemeExtension>();
    if (extension != null) return extension;
    final palette =
        theme.extension<AppPaletteThemeExtension>()?.palette ??
        TweakcnThemes.t3Chat;
    final TweakcnThemeVariant variant = palette.variantFor(theme.brightness);
    final tokens = theme.brightness == Brightness.dark
        ? AppColorTokens.dark(theme: palette)
        : AppColorTokens.light(theme: palette);
    final SurfaceThemeExtension surfaces =
        theme.extension<SurfaceThemeExtension>() ??
        SurfaceThemeExtension.fromVariant(variant);
    final ShadowThemeExtension shadows =
        theme.extension<ShadowThemeExtension>() ??
        ShadowThemeExtension.standard();
    final ShapeThemeExtension shapes =
        theme.extension<ShapeThemeExtension>() ??
        ShapeThemeExtension.fromVariant(variant);
    return ConduitThemeExtension.create(
      theme: palette,
      tokens: tokens,
      brightness: theme.brightness,
      surfaces: surfaces,
      shadows: shadows,
      shapes: shapes,
    );
  }
}

/// Platform convention used by adaptive controls and navigation chrome.
extension ConduitPlatformContext on BuildContext {
  bool get usesCupertinoChrome => switch (Theme.of(this).platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => true,
    _ => false,
  };
}

/// Motion preferences shared by interactive and continuously updating UI.
///
/// MediaQuery is authoritative when a subtree overrides the platform setting
/// (including widget tests). The platform value keeps the fallback correct for
/// contexts mounted without a MediaQuery ancestor.
extension ConduitMotionContext on BuildContext {
  bool get reduceMotion {
    final accessibilityFeatures =
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures;
    return (MediaQuery.maybeDisableAnimationsOf(this) ??
            accessibilityFeatures.disableAnimations) ||
        accessibilityFeatures.reduceMotion;
  }

  Duration motionDuration(Duration duration) =>
      reduceMotion ? Duration.zero : duration;
}

extension ConduitColorTokensContext on BuildContext {
  AppColorTokens get colorTokens {
    final theme = Theme.of(this);
    final tokens = theme.extension<AppColorTokens>();
    if (tokens != null) return tokens;
    final palette =
        theme.extension<AppPaletteThemeExtension>()?.palette ??
        TweakcnThemes.t3Chat;
    return theme.brightness == Brightness.dark
        ? AppColorTokens.dark(theme: palette)
        : AppColorTokens.light(theme: palette);
  }
}

extension ConduitPaletteContext on BuildContext {
  TweakcnThemeDefinition get conduitPalette {
    return Theme.of(this).extension<AppPaletteThemeExtension>()?.palette ??
        TweakcnThemes.t3Chat;
  }
}

extension SidebarThemeContext on BuildContext {
  SidebarThemeExtension get sidebarTheme {
    final theme = Theme.of(this);
    final extension = theme.extension<SidebarThemeExtension>();
    if (extension != null) return extension;
    final palette =
        theme.extension<AppPaletteThemeExtension>()?.palette ??
        TweakcnThemes.t3Chat;
    final TweakcnThemeVariant variant = palette.variantFor(theme.brightness);
    return SidebarThemeExtension.fromVariant(variant);
  }
}
