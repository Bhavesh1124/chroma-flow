import 'package:flutter/material.dart';

import '../core/models/enums.dart';

class AppThemeData {
  final String id;
  final String name;
  final String subtitle;
  final int requiredStars;
  final Color background;
  final Color backgroundAccent;
  final Color surface;
  final Color primaryText;
  final Color secondaryText;
  final Color trackBase;
  final Color trackRail;
  final Color trackArrow;
  final Color obstacleFill;
  final Color obstacleStripe;
  final Color switchRing;
  final Color containerGlass;
  final Color containerBorder;
  final Color primaryButton;
  final Map<BallColor, Color> ballColors;

  const AppThemeData({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.requiredStars,
    required this.background,
    required this.backgroundAccent,
    required this.surface,
    required this.primaryText,
    required this.secondaryText,
    required this.trackBase,
    required this.trackRail,
    required this.trackArrow,
    required this.obstacleFill,
    required this.obstacleStripe,
    required this.switchRing,
    required this.containerGlass,
    required this.containerBorder,
    required this.primaryButton,
    required this.ballColors,
  });

  Color colorFor(BallColor c) => ballColors[c] ?? const Color(0xFF5599F5);
}

class ThemeManager {
  // Exact primary palette from CHROMA FLOW specification
  static const Color coral = Color(0xFFF46B75);
  static const Color yellow = Color(0xFFF5C451);
  static const Color blue = Color(0xFF5599F5);
  static const Color mint = Color(0xFF55C6A0);
  static const Color purple = Color(0xFFA47BE8);

  static const AppThemeData pastelWorld = AppThemeData(
    id: 'pastel',
    name: 'Pastel World',
    subtitle: 'Soft sunlit toy studio',
    requiredStars: 0,
    background: Color(0xFFF8F7F2),
    backgroundAccent: Color(0xFFEFECE2),
    surface: Color(0xFFFFFFFF),
    primaryText: Color(0xFF292B35),
    secondaryText: Color(0xFF858895),
    trackBase: Color(0xFFEBE9E1),
    trackRail: Color(0xFFDAD6CA),
    trackArrow: Color(0xFF9C9FA9),
    obstacleFill: Color(0xFFD5D7DF),
    obstacleStripe: Color(0xFFBDC0CC),
    switchRing: Color(0xFF292B35),
    containerGlass: Color(0xFFFFFFFF),
    containerBorder: Color(0xFFE2E0D8),
    primaryButton: Color(0xFF5599F5),
    ballColors: {
      BallColor.coral: coral,
      BallColor.yellow: yellow,
      BallColor.blue: blue,
      BallColor.mint: mint,
      BallColor.purple: purple,
      BallColor.rainbow: Color(0xFFA47BE8),
    },
  );

  static const AppThemeData oceanWorld = AppThemeData(
    id: 'ocean',
    name: 'Ocean World',
    subtitle: 'Calm seafoam & pearl glass',
    requiredStars: 20,
    background: Color(0xFFEEF6FA),
    backgroundAccent: Color(0xFFDCEDF5),
    surface: Color(0xFFFFFFFF),
    primaryText: Color(0xFF1F3242),
    secondaryText: Color(0xFF6B8598),
    trackBase: Color(0xFFD7E8F1),
    trackRail: Color(0xFFBBD7E6),
    trackArrow: Color(0xFF6B93AB),
    obstacleFill: Color(0xFFB8CAD6),
    obstacleStripe: Color(0xFF96AFC0),
    switchRing: Color(0xFF1F3242),
    containerGlass: Color(0xFFF7FCFF),
    containerBorder: Color(0xFFC5DDE9),
    primaryButton: Color(0xFF3999C6),
    ballColors: {
      BallColor.coral: Color(0xFFF2737D),
      BallColor.yellow: Color(0xFFF5C95B),
      BallColor.blue: Color(0xFF3C8CE7),
      BallColor.mint: Color(0xFF3BBFA0),
      BallColor.purple: Color(0xFF8C7AE6),
      BallColor.rainbow: Color(0xFF3BBFA0),
    },
  );

  static const AppThemeData candyWorld = AppThemeData(
    id: 'candy',
    name: 'Candy World',
    subtitle: 'Playful blush & lilac pop',
    requiredStars: 45,
    background: Color(0xFFFDF2F6),
    backgroundAccent: Color(0xFFF8E1EB),
    surface: Color(0xFFFFFFFF),
    primaryText: Color(0xFF38263A),
    secondaryText: Color(0xFF917594),
    trackBase: Color(0xFFF2DFEA),
    trackRail: Color(0xFFE4C5D7),
    trackArrow: Color(0xFFAA7FA0),
    obstacleFill: Color(0xFFDCC4D4),
    obstacleStripe: Color(0xFFC6A4BB),
    switchRing: Color(0xFF38263A),
    containerGlass: Color(0xFFFFFAFC),
    containerBorder: Color(0xFFEAD0DF),
    primaryButton: Color(0xFFEF6A8B),
    ballColors: {
      BallColor.coral: Color(0xFFF65D79),
      BallColor.yellow: Color(0xFFFFC845),
      BallColor.blue: Color(0xFF5A96FA),
      BallColor.mint: Color(0xFF4CD1A5),
      BallColor.purple: Color(0xFFB172EE),
      BallColor.rainbow: Color(0xFFF65D79),
    },
  );

  static const List<AppThemeData> allThemes = [
    pastelWorld,
    oceanWorld,
    candyWorld,
  ];

  static AppThemeData byId(String id) {
    for (final t in allThemes) {
      if (t.id == id) return t;
    }
    return pastelWorld;
  }

  /// Distinct accessibility glyphs drawn inside balls & containers when
  /// Color Accessibility mode is enabled.
  static String glyphLabel(BallColor color) {
    switch (color) {
      case BallColor.coral:
        return '●';
      case BallColor.yellow:
        return '▲';
      case BallColor.blue:
        return '◆';
      case BallColor.mint:
        return '■';
      case BallColor.purple:
        return '★';
      case BallColor.rainbow:
        return '✦';
    }
  }
}
