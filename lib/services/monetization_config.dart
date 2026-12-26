/// Central configuration for CHROMA FLOW monetization & hint economy.
///
/// Replace placeholder unit IDs with real Google AdMob IDs and configure
/// matching product SKUs in Google Play Console when ready to publish.
class MonetizationConfig {
  /// Master switch for ads. Keep false for pure offline / QA builds.
  static const bool adsEnabled = false;

  /// Interstitials are strictly off during gameplay and only considered
  /// after every [interstitialEveryNLevels] completed levels when
  /// [adsEnabled] is true and the user has not bought [skuRemoveAds].
  static const int interstitialEveryNLevels = 4;

  /// Maximum optional rewarded-ad hint claims per local calendar day.
  static const int dailyRewardedHintCap = 3;

  /// Starting free hint bank for new players.
  static const int starterHints = 5;

  // --- Placeholder AdMob Unit IDs (replace before production release) ---
  static const String androidRewardedHintUnitId =
      'ca-app-pub-3940256099942544/5224354917'; // Google test rewarded ID
  static const String androidInterstitialUnitId =
      'ca-app-pub-3940256099942544/1033173712'; // Google test interstitial ID

  // --- Google Play Billing Product SKUs ---
  static const String skuRemoveAds = 'chromaflow_remove_ads';
  static const String skuHintPack5 = 'chromaflow_hints_5';
  static const String skuHintPack20 = 'chromaflow_hints_20';
  static const String skuUnlockAllThemes = 'chromaflow_unlock_themes';
}

enum RewardPlacement {
  hintRefill,
  dailyBonusHint,
}

enum InterstitialPlacement {
  levelComplete,
}

class StoreProduct {
  final String sku;
  final String title;
  final String description;
  final String displayPrice;
  final int hintBonus;
  final bool removesAds;
  final bool unlocksAllThemes;

  const StoreProduct({
    required this.sku,
    required this.title,
    required this.description,
    required this.displayPrice,
    this.hintBonus = 0,
    this.removesAds = false,
    this.unlocksAllThemes = false,
  });

  static const List<StoreProduct> catalog = [
    StoreProduct(
      sku: MonetizationConfig.skuHintPack5,
      title: '5 Hints Pack',
      description: 'Handy boost for tricky sorting puzzles.',
      displayPrice: '\$0.99',
      hintBonus: 5,
    ),
    StoreProduct(
      sku: MonetizationConfig.skuHintPack20,
      title: '20 Hints Bundle',
      description: 'Best value hint pack for all 30 levels.',
      displayPrice: '\$2.99',
      hintBonus: 20,
    ),
    StoreProduct(
      sku: MonetizationConfig.skuUnlockAllThemes,
      title: 'All Worlds Pack',
      description: 'Unlock Ocean & Candy Worlds instantly.',
      displayPrice: '\$1.99',
      unlocksAllThemes: true,
    ),
    StoreProduct(
      sku: MonetizationConfig.skuRemoveAds,
      title: 'Remove Ads',
      description: 'Forever remove optional between-level ads.',
      displayPrice: '\$2.99',
      removesAds: true,
    ),
  ];
}

class MonetizationResult {
  final bool success;
  final String message;
  final int hintsGranted;
  final bool adsRemoved;
  final bool themesUnlocked;

  const MonetizationResult({
    required this.success,
    required this.message,
    this.hintsGranted = 0,
    this.adsRemoved = false,
    this.themesUnlocked = false,
  });
}
