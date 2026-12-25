// SPDX-License-Identifier: MIT
// The app in spezado's brand (spezado/brand/README.md) on kernoid's design system: deep-sea petrol and copper bronze as
// equals, paper in light mode, night in dark mode; headings in Domitian (bundled, OFL-1.1), text in the system font.

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:kernoid_ui/ui.dart';

const serif = 'Domitian';

/// The system's own font for text, by the name each system knows it under; where it is unknown, Flutter takes the default.
String get _systemFont => switch (defaultTargetPlatform) {
  TargetPlatform.macOS || TargetPlatform.iOS => '.AppleSystemUIFont',
  TargetPlatform.windows => 'Segoe UI',
  TargetPlatform.android => 'Roboto',
  _ => 'sans-serif',
};

/// spezado's name, colours and lockup, where kernoid's would be.
final spezadoBrand = KBrand(
  title: (_) => 'spezado',
  light: KTokens.lightTokens.copyWith(
    bg: const Color(0xFFF4EEE8),
    panel: const Color(0xFFFFFFFF),
    surface: const Color(0xFFFFFFFF),
    raised: const Color(0xFFF8F4F0),
    hover: const Color(0xFFF4EEE8),
    line: const Color(0x240A2C33),
    lineStrong: const Color(0x590A2C33),
    text: const Color(0xFF0A2C33),
    muted: const Color(0xFF4E6266),
    faint: const Color(0xFF6F8185),
    accent: const Color(0xFF985A34),
    accentSoft: const Color(0x1F985A34),
    accentText: const Color(0xFFF4EEE8),
    violet: const Color(0xFF0A2C33),
    error: const Color(0xFFA3322A),
    errorSoft: const Color(0x14A3322A),
    sans: _systemFont,
  ),
  dark: KTokens.darkTokens.copyWith(
    bg: const Color(0xFF071F25),
    panel: const Color(0xFF0D2A31),
    surface: const Color(0xFF0D2A31),
    raised: const Color(0xFF14353D),
    hover: const Color(0xFF14353D),
    line: const Color(0x24F4EEE8),
    lineStrong: const Color(0x59F4EEE8),
    text: const Color(0xFFF4EEE8),
    muted: const Color(0xFF9FB2B4),
    faint: const Color(0xFF7C9194),
    accent: const Color(0xFFD59A70),
    accentSoft: const Color(0x1FD59A70),
    accentText: const Color(0xFF071F25),
    violet: const Color(0xFFF4EEE8),
    error: const Color(0xFFF0907F),
    errorSoft: const Color(0x1FF0907F),
    sans: _systemFont,
  ),
  wordmark: (context, size) => SvgPicture.asset(
    context.k.dark ? 'assets/brand/spezado-lockup-on-dark.svg' : 'assets/brand/spezado-lockup-on-light.svg',
    height: size,
    semanticsLabel: 'spezado',
  ),
);

/// The title of a page.
TextStyle titleStyle(BuildContext context) =>
    TextStyle(fontFamily: serif, fontWeight: FontWeight.w700, fontSize: 24, height: 1.3, color: context.k.text);

/// A heading within a page.
TextStyle headingStyle(BuildContext context) => titleStyle(context).copyWith(fontSize: 19);
