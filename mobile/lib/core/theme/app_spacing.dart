import 'package:flutter/material.dart';

/// 4pt grid. The design's real gaps are 4,5,6,8,9,10,11,12,13,14 — drifty in
/// the same way as its type scale. Normalized per the approved decision:
/// 5→4, 6→8, 9→8, 10→12, 11→12, 13→12, 14→16, 15→16.
class AppSpacing {
  const AppSpacing._();

  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const xxxl = 32.0;
}

/// Kept at the design's literal values — radii are not drifty, and the 99px
/// pill is the design's signature. Note the primary CTA uses [card] (14), not
/// [pill]; the pill is for badges and chips.
class AppRadius {
  const AppRadius._();

  static const sm = 6.0;
  static const md = 12.0;
  static const card = 14.0;
  static const lg = 16.0;
  static const pill = 99.0;
}

/// Elevation tokens. The prototype's `rgba(11,11,18,0.45) 0 30px 60px -20px`
/// is deliberately absent: it occurs exactly 41 times — once per phone-mockup
/// frame — and is gallery chrome, not an app token.
class AppShadows {
  const AppShadows._();

  /// rgba(16,24,40,0.05) 0 2px 8px — the standard card shadow (40 uses).
  static const card = <BoxShadow>[
    BoxShadow(color: Color(0x0D101828), blurRadius: 8, offset: Offset(0, 2)),
  ];

  /// rgba(16,24,40,0.04) 0 2px 8px — a lighter variant (21 uses).
  static const cardAlt = <BoxShadow>[
    BoxShadow(color: Color(0x0A101828), blurRadius: 8, offset: Offset(0, 2)),
  ];

  /// rgba(0,151,167,0.55) 0 10px 24px -8px — the primary CTA glow.
  /// The CSS -8px spread maps to BoxShadow.spreadRadius.
  static const tealGlow = <BoxShadow>[
    BoxShadow(
      color: Color(0x8C0097A7),
      blurRadius: 24,
      spreadRadius: -8,
      offset: Offset(0, 10),
    ),
  ];
}
