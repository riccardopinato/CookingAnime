import 'dart:async';

import 'package:animekitchen/core/monetization/entitlement.dart';
import 'package:animekitchen/core/monetization/entitlement_provider.dart';
import 'package:animekitchen/core/monetization/purchase_config.dart';
import 'package:animekitchen/core/monetization/purchase_gateway_native.dart';
import 'package:animekitchen/core/monetization/purchase_provider.dart';
import 'package:animekitchen/core/persistence/shared_preferences_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _productId = 'remove_ads_lifetime';

class _FakePlay extends InAppPurchasePlatform {
  final purchases = StreamController<List<PurchaseDetails>>.broadcast();
  int acknowledgements = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => purchases.stream;

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {
    acknowledgements++;
  }

  /// Matches 0.5.5 restorePurchases: build genuine SDK wrapper details and
  /// overwrite the Dart status to restored regardless of native state.
  void restore(PurchaseStateWrapper state, {String token = 'synthetic'}) {
    final details = GooglePlayPurchaseDetails.fromPurchase(PurchaseWrapper(
      orderId: '',
      packageName: 'com.riccardopinato.animekitchen',
      purchaseTime: 1700000000000,
      purchaseToken: token,
      signature: 'fixture-only',
      products: [_productId],
      isAutoRenewing: false,
      originalJson: '{}',
      isAcknowledged: false,
      purchaseState: state,
    )).single;
    details.status = PurchaseStatus.restored;
    purchases.add([details]);
  }
}

Future<void> _flush() async {
  for (var i = 0; i < 8; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Play restore masks pending: never cache or acknowledge before purchased',
      () async {
    // Use the fake dispatcher, never a device, BillingClient or real token.
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final play = _FakePlay();
    InAppPurchasePlatform.instance = play;
    final gateway = NativePurchaseGateway();
    addTearDown(() async {
      await gateway.dispose();
      await play.purchases.close();
    });
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      purchaseGatewayProvider.overrideWithValue(gateway),
      purchaseConfigProvider.overrideWithValue(const PurchaseRuntimeConfig(
        billingEnabled: true,
        sandboxVerification: true,
        lifetimeProductId: _productId,
      )),
    ]);
    addTearDown(c.dispose);
    c.read(purchaseControllerProvider);
    await _flush();
    play.restore(PurchaseStateWrapper.pending);
    await _flush();
    expect(c.read(entitlementProvider).plan, AppPlan.free);
    expect(c.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.pending);
    expect(play.acknowledgements, 0);
    expect(prefs.containsKey('qa_sandbox_lifetime_entitlement_v2'), isFalse);

    play.restore(PurchaseStateWrapper.unspecified_state, token: 'unverified');
    await _flush();
    expect(c.read(entitlementProvider).plan, AppPlan.free);
    expect(play.acknowledgements, 0);
    expect(prefs.containsKey('qa_sandbox_lifetime_entitlement_v2'), isFalse);

    play.restore(PurchaseStateWrapper.purchased);
    await _flush();
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(c.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.restored);
    expect(play.acknowledgements, 1);

    // Empty order ID in both objects: stable Play token still deduplicates.
    play.restore(PurchaseStateWrapper.purchased);
    await _flush();
    expect(play.acknowledgements, 1);
  });
}
