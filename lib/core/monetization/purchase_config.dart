import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class PurchaseRuntimeConfig {
  const PurchaseRuntimeConfig({
    required this.billingEnabled,
    required this.sandboxVerification,
    required this.lifetimeProductId,
  });

  factory PurchaseRuntimeConfig.environment() {
    return PurchaseRuntimeConfig(
      billingEnabled: kDebugMode && !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          const bool.fromEnvironment(
        'ANIME_KITCHEN_BILLING_ENABLED',
        defaultValue: false,
      ),
      sandboxVerification: kDebugMode && !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android &&
          const bool.fromEnvironment(
        'ANIME_KITCHEN_BILLING_SANDBOX',
        defaultValue: false,
      ),
      lifetimeProductId: const String.fromEnvironment(
        'ANIME_KITCHEN_LIFETIME_PRODUCT_ID',
        defaultValue: 'remove_ads_lifetime',
      ),
    );
  }

  final bool billingEnabled;
  final bool sandboxVerification;
  final String lifetimeProductId;
}

final purchaseConfigProvider = Provider<PurchaseRuntimeConfig>((ref) {
  return PurchaseRuntimeConfig.environment();
});
