import 'package:flutter/material.dart';

import '../../core/game_manager.dart';
import '../../services/monetization_config.dart';
import '../../services/theme_manager.dart';
import '../widgets/bounce_button.dart';

/// Clean, non-intrusive bottom sheet for Limited Hints & monetization hooks
/// (Rewarded Ad hook + Google Play Billing product catalog).
class ShopSheet extends StatefulWidget {
  final GameManager gameManager;

  const ShopSheet({super.key, required this.gameManager});

  static Future<void> show(BuildContext context, GameManager gm) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShopSheet(gameManager: gm),
    );
  }

  @override
  State<ShopSheet> createState() => _ShopSheetState();
}

class _ShopSheetState extends State<ShopSheet> {
  String? _feedback;
  bool _busy = false;

  Future<void> _watchAd() async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    final res = await widget.gameManager.claimRewardedAdHint();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _feedback = res.message;
    });
  }

  Future<void> _buy(StoreProduct product) async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    final res = await widget.gameManager.purchaseProduct(product);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _feedback = res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final gm = widget.gameManager;
    final t = gm.theme;
    final remainingToday = (MonetizationConfig.dailyRewardedHintCap -
            gm.saveManager.data.hintRewardsToday)
        .clamp(0, MonetizationConfig.dailyRewardedHintCap);

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: t.containerBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.lightbulb_rounded, color: ThemeManager.yellow, size: 26),
                const SizedBox(width: 8),
                Text(
                  'Hints & Extras',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: t.primaryText,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: t.backgroundAccent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '${gm.hintsRemaining} left',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: t.primaryText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Earn free hints on Daily Puzzles and every 5th level, or top up below.',
              style: TextStyle(fontSize: 12.5, color: t.secondaryText),
            ),
            const SizedBox(height: 14),

            // Rewarded Ad option
            BounceButton(
              onTap: _busy ? null : _watchAd,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: ThemeManager.mint.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: ThemeManager.mint, width: 1.5),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.play_circle_fill_rounded,
                        color: ThemeManager.mint, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Get +1 Free Hint',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: t.primaryText,
                            ),
                          ),
                          Text(
                            gm.monetization.isLiveProvider
                                ? 'Watch short ad ($remainingToday left today)'
                                : 'Rewarded Ad Hook · Offline preview ($remainingToday/3)',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: t.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: ThemeManager.mint),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Store catalog (Play Billing hooks)
            ...StoreProduct.catalog.map((product) {
              final owned =
                  gm.saveManager.data.purchasedSkus.contains(product.sku);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: BounceButton(
                  onTap: (_busy || owned) ? null : () => _buy(product),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: t.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: t.containerBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: t.primaryText,
                                ),
                              ),
                              Text(
                                product.description,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: t.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: owned ? t.trackRail : t.primaryButton,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            owned ? 'Owned' : product.displayPrice,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            if (_feedback != null) ...[
              const SizedBox(height: 4),
              Text(
                _feedback!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: ThemeManager.blue,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
