import 'monetization_config.dart';

/// Abstract monetization interface so Google AdMob and Google Play Billing
/// can be plugged in later without modifying any core game logic.
abstract class MonetizationService {
  bool get isLiveProvider;

  bool isRewardedAdReady(RewardPlacement placement);

  Future<MonetizationResult> showRewardedAd(RewardPlacement placement);

  Future<void> maybeShowInterstitial(
    InterstitialPlacement placement, {
    required bool adsRemoved,
    required int completedLevelCount,
  });

  Future<MonetizationResult> purchaseProduct(StoreProduct product);

  Future<List<String>> restorePurchases();
}

/// Safe offline-first implementation used when live AdMob / Play Billing SDKs
/// are not yet attached or the player is in airplane mode.
class OfflineStubMonetizationService implements MonetizationService {
  const OfflineStubMonetizationService();

  @override
  bool get isLiveProvider => false;

  @override
  bool isRewardedAdReady(RewardPlacement placement) => true;

  @override
  Future<MonetizationResult> showRewardedAd(RewardPlacement placement) async {
    // In offline demo mode, politely grants +1 preview hint so the flow
    // is testable end-to-end with zero network requirement.
    return const MonetizationResult(
      success: true,
      message: 'Offline preview: +1 Hint granted (AdMob hook ready).',
      hintsGranted: 1,
    );
  }

  @override
  Future<void> maybeShowInterstitial(
    InterstitialPlacement placement, {
    required bool adsRemoved,
    required int completedLevelCount,
  }) async {
    if (!MonetizationConfig.adsEnabled || adsRemoved) return;
    if (completedLevelCount % MonetizationConfig.interstitialEveryNLevels != 0) {
      return;
    }
    // Live SDK interstitial display goes here.
  }

  @override
  Future<MonetizationResult> purchaseProduct(StoreProduct product) async {
    return MonetizationResult(
      success: false,
      message:
          'Play Billing is not connected in this offline build (${product.sku}).',
    );
  }

  @override
  Future<List<String>> restorePurchases() async => const [];
}
