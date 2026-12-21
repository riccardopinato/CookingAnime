import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:animekitchen/core/monetization/consent.dart';
import 'package:animekitchen/core/monetization/consent_provider.dart';
import 'package:animekitchen/core/monetization/entitlement.dart';
import 'package:animekitchen/core/monetization/entitlement_provider.dart';
import 'package:animekitchen/core/monetization/purchase_config.dart';
import 'package:animekitchen/core/monetization/purchase_gateway.dart';
import 'package:animekitchen/core/monetization/purchase_provider.dart';
import 'package:animekitchen/core/persistence/shared_preferences_provider.dart';

const _productId = 'remove_ads_lifetime';

Future<void> _flushAsyncWork() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

class _FakePurchaseGateway implements PurchaseGateway {
  final _events =
      StreamController<StorePurchaseEvent>.broadcast(sync: true);

  int completions = 0;
  int buys = 0;
  int restores = 0;
  bool emitRestore = true;
  bool validReceipt = true;
  bool cancelWithoutProduct = false;
  bool failCompletionOnce = false;
  bool offline = false;
  Completer<void>? delayedCompletion;

  void emit(StorePurchaseStatus status, {String key = 'purchase-1'}) {
    _events.add(StorePurchaseEvent(
      transactionKey: key,
      productId: _productId,
      status: status,
      verificationData: 'sandbox-receipt',
      verificationSource: 'sandbox',
      needsCompletion: status == StorePurchaseStatus.purchased ||
          status == StorePurchaseStatus.restored,
    ));
  }
  Completer<StoreOffer?>? delayedOffer;
  final List<String> completionKeys = [];

  @override
  bool get isSupported => true;

  @override
  Stream<StorePurchaseEvent> get events => _events.stream;

  @override
  Future<StoreOffer?> loadOffer(String productId) async {
    if (offline) throw StateError('synthetic offline');
    if (delayedOffer != null) return delayedOffer!.future;
    return const StoreOffer(
      productId: _productId,
      title: 'Lifetime',
      description: 'Remove ads forever',
      price: '€4.99',
    );
  }

  @override
  Future<bool> buyNonConsumable() async {
    buys++;
    if (cancelWithoutProduct) {
      _events.add(const StorePurchaseEvent(
        transactionKey: 'cancel-1',
        productId: '',
        status: StorePurchaseStatus.canceled,
        verificationData: '',
        verificationSource: '',
        needsCompletion: false,
      ));
      return true;
    }
    _events.add(
      StorePurchaseEvent(
        transactionKey: 'purchase-1',
        productId: _productId,
        status: StorePurchaseStatus.purchased,
        verificationData: validReceipt ? 'sandbox-receipt' : '',
        verificationSource: 'sandbox',
        needsCompletion: true,
      ),
    );
    return true;
  }

  @override
  Future<void> restorePurchases() async {
    restores++;
    if (offline) throw StateError('synthetic offline');
    if (emitRestore) {
      _events.add(
        const StorePurchaseEvent(
          transactionKey: 'restore-1',
          productId: _productId,
          status: StorePurchaseStatus.restored,
          verificationData: 'sandbox-restore',
          verificationSource: 'sandbox',
          needsCompletion: true,
        ),
      );
    }
  }

  @override
  Future<void> completePurchase(String transactionKey) async {
    completions++;
    completionKeys.add(transactionKey);
    await delayedCompletion?.future;
    if (failCompletionOnce) {
      failCompletionOnce = false;
      throw StateError('simulated acknowledgement failure');
    }
  }

  @override
  Future<void> dispose() async {
    await _events.close();
  }
}

ProviderContainer _container({
  required SharedPreferences prefs,
  required PurchaseGateway gateway,
  required bool sandboxVerification,
}) {
  return ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      purchaseGatewayProvider.overrideWithValue(gateway),
      purchaseConfigProvider.overrideWithValue(
        PurchaseRuntimeConfig(
          billingEnabled: true,
          sandboxVerification: sandboxVerification,
          lifetimeProductId: _productId,
        ),
      ),
    ],
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('verified sandbox purchase grants and caches lifetime', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway();
    final container = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(container.dispose);

    container.read(purchaseControllerProvider);
    await _flushAsyncWork();

    expect(
      container.read(purchaseControllerProvider).availability,
      PurchaseAvailability.ready,
    );
    expect(container.read(entitlementProvider).plan, AppPlan.free);
    final consent = container.read(consentProvider.notifier);
    consent.setLocalPreference(AdPrivacyPreference.allowAds);
    consent.applyProviderResolution(ProviderConsentSnapshot(
      status: ConsentProviderStatus.eligible,
      source: ConsentProviderSource.qaOverride,
      resolvedAt: DateTime.utc(2026, 12, 15),
    ));
    expect(container.read(productLimitsProvider).canRequestAds, isTrue);

    await container
        .read(purchaseControllerProvider.notifier)
        .buyLifetime();
    await _flushAsyncWork();

    final entitlement = container.read(entitlementProvider);
    expect(entitlement.plan, AppPlan.lifetime);
    expect(entitlement.source, EntitlementSource.qaOverride);
    expect(container.read(productLimitsProvider).canRequestAds, isFalse);
    expect(gateway.completions, 1);
    expect(prefs.getBool('qa_sandbox_lifetime_entitlement_v2'), isTrue);

    final restarted = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        purchaseConfigProvider.overrideWithValue(
          const PurchaseRuntimeConfig(
            billingEnabled: true,
            sandboxVerification: true,
            lifetimeProductId: _productId,
          ),
        ),
      ],
    );
    addTearDown(restarted.dispose);

    final cached = restarted.read(entitlementProvider);
    expect(cached.plan, AppPlan.lifetime);
    expect(cached.source, EntitlementSource.offlineCache);

    final production = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      purchaseConfigProvider.overrideWithValue(const PurchaseRuntimeConfig(
        billingEnabled: false,
        sandboxVerification: false,
        lifetimeProductId: _productId,
      )),
    ]);
    addTearDown(production.dispose);
    expect(production.read(entitlementProvider).plan, AppPlan.free);
  });

  test('legacy sandbox cache cannot carry forward an unconfirmed restore',
      () async {
    SharedPreferences.setMockInitialValues({
      'qa_sandbox_lifetime_entitlement_v1': true,
      'qa_sandbox_lifetime_verified_at_v1': '2026-12-17T00:00:00Z',
      'unrelated_recipe_fixture': 'preserve',
    });
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway();
    final c = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(c.dispose);
    final controller = c.read(purchaseControllerProvider.notifier);
    expect(c.read(entitlementProvider).plan, AppPlan.free);
    await controller.restore();
    await _flushAsyncWork();
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(prefs.getString('unrelated_recipe_fixture'), 'preserve');
    expect(prefs.getBool('qa_sandbox_lifetime_entitlement_v2'), isTrue);
    expect(prefs.getBool('qa_sandbox_lifetime_entitlement_v1'), isTrue);
  });

  test('verified restore grants lifetime', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway();
    final container = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(container.dispose);

    container.read(purchaseControllerProvider);
    await _flushAsyncWork();

    await container.read(purchaseControllerProvider.notifier).restore();
    await _flushAsyncWork();

    expect(container.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(
      container.read(purchaseControllerProvider).flowStatus,
      PurchaseFlowStatus.restored,
    );
    expect(gateway.completions, 1);
  });

  test('billing stays locked when no purchase verifier is ready', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway();
    final container = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: false,
    );
    addTearDown(container.dispose);

    final purchase = container.read(purchaseControllerProvider);

    expect(
      purchase.availability,
      PurchaseAvailability.verificationUnavailable,
    );

    await container
        .read(purchaseControllerProvider.notifier)
        .buyLifetime();

    expect(container.read(entitlementProvider).plan, AppPlan.free);
    expect(gateway.completions, 0);
  });

  test('late offer does not erase restore result', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()
      ..delayedOffer = Completer<StoreOffer?>();
    final container = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(container.dispose);
    container.read(purchaseControllerProvider);
    await container.read(purchaseControllerProvider.notifier).restore();
    await _flushAsyncWork();
    expect(container.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.restored);
    gateway.delayedOffer!.complete(const StoreOffer(
      productId: _productId,
      title: 'Lifetime',
      description: 'Remove ads forever',
      price: 'test',
    ));
    await _flushAsyncWork();
    expect(container.read(purchaseControllerProvider).availability,
        PurchaseAvailability.ready);
    expect(container.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.restored);
  });

  test('restore retries failed acknowledgement after durable delivery',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()
      ..failCompletionOnce = true
      ..emitRestore = false;
    final container = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(container.dispose);
    container.read(purchaseControllerProvider);
    await _flushAsyncWork();
    await container.read(purchaseControllerProvider.notifier).buyLifetime();
    await _flushAsyncWork();
    expect(container.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(container.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.error);
    expect(gateway.completionKeys, ['purchase-1']);
    await container.read(purchaseControllerProvider.notifier).restore();
    await _flushAsyncWork();
    expect(gateway.completionKeys, ['purchase-1', 'purchase-1']);
    expect(container.read(entitlementProvider).plan, AppPlan.lifetime);
    await container.read(purchaseControllerProvider.notifier).restore();
    expect(gateway.completions, 2);
  });

  test('productless cancellation releases active purchase flow', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()..cancelWithoutProduct = true;
    final container = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(container.dispose);
    container.read(purchaseControllerProvider);
    await _flushAsyncWork();
    await container.read(purchaseControllerProvider.notifier).buyLifetime();
    await _flushAsyncWork();
    expect(container.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.canceled);
    expect(container.read(entitlementProvider).plan, AppPlan.free);
    expect(gateway.completions, 0);
    gateway.cancelWithoutProduct = false;
    await container.read(purchaseControllerProvider.notifier).buyLifetime();
    await _flushAsyncWork();
    expect(container.read(entitlementProvider).plan, AppPlan.lifetime);
  });

  test('same transaction is acknowledged only once under redelivery',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()
      ..delayedCompletion = Completer<void>();
    final c = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(c.dispose);
    final controller = c.read(purchaseControllerProvider.notifier);
    await _flushAsyncWork();
    await controller.buyLifetime();
    await _flushAsyncWork();
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(gateway.completions, 1);
    // Store can send the same order again while acknowledgement is in flight.
    gateway.emit(StorePurchaseStatus.restored);
    await _flushAsyncWork();
    expect(gateway.completions, 1);
    gateway.delayedCompletion!.complete();
    await _flushAsyncWork();
    gateway.emit(StorePurchaseStatus.purchased);
    await _flushAsyncWork();
    expect(gateway.completions, 1);
  });

  test('pending and failure never grant or acknowledge an entitlement', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway();
    final c = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(c.dispose);
    c.read(purchaseControllerProvider);
    await _flushAsyncWork();
    for (final (event, expected) in [
      (StorePurchaseStatus.pending, PurchaseFlowStatus.pending),
      (StorePurchaseStatus.error, PurchaseFlowStatus.error),
      (StorePurchaseStatus.canceled, PurchaseFlowStatus.canceled),
    ]) {
      gateway.emit(event);
      await _flushAsyncWork();
      expect(c.read(purchaseControllerProvider).flowStatus, expected);
      expect(c.read(entitlementProvider).plan, AppPlan.free);
      expect(gateway.completions, 0);
    }
  });

  test('settled pending UI may restore without initiating a second buy', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()..emitRestore = false;
    final c = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(c.dispose);
    final controller = c.read(purchaseControllerProvider.notifier);
    await _flushAsyncWork();
    gateway.emit(StorePurchaseStatus.pending);
    await _flushAsyncWork();
    await controller.buyLifetime();
    expect(gateway.buys, 0);
    // If Play sends no new callback, a query need not require restarting.
    await controller.restore();
    expect(gateway.restores, 1);
    expect(c.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.pending);
    expect(c.read(entitlementProvider).plan, AppPlan.free);
    expect(gateway.completions, 0);
    gateway.emit(StorePurchaseStatus.purchased);
    await _flushAsyncWork();
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(gateway.completions, 1);
  });

  test('offline offer and restore do not revoke verified sandbox cache',
      () async {
    SharedPreferences.setMockInitialValues({
      'qa_sandbox_lifetime_entitlement_v2': true,
      'qa_sandbox_lifetime_verified_at_v2': '2026-12-19T00:00:00Z',
      'unrelated_recipe_fixture': 'preserve',
    });
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()..offline = true;
    final c = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(c.dispose);
    final controller = c.read(purchaseControllerProvider.notifier);
    await _flushAsyncWork();
    expect(c.read(purchaseControllerProvider).availability,
        PurchaseAvailability.unavailable);

    await controller.buyLifetime();
    await controller.restore();

    expect(c.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.error);
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(c.read(entitlementProvider).source, EntitlementSource.offlineCache);
    expect(c.read(productLimitsProvider).canRequestAds, isFalse);
    expect(prefs.getBool('qa_sandbox_lifetime_entitlement_v2'), isTrue);
    expect(prefs.getString('unrelated_recipe_fixture'), 'preserve');
    expect(gateway.buys, 0);
    expect(gateway.restores, 1);
    expect(gateway.completions, 0);
  });

  test('offline restore preserves pending until verified restore, no re-buy',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway();
    final c = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(c.dispose);
    final controller = c.read(purchaseControllerProvider.notifier);
    await _flushAsyncWork();
    gateway.emit(StorePurchaseStatus.pending, key: 'restore-1');
    await _flushAsyncWork();
    gateway.offline = true;

    await controller.restore();
    await controller.buyLifetime();

    expect(c.read(purchaseControllerProvider).awaitingPayment, isTrue);
    expect(c.read(entitlementProvider).plan, AppPlan.free);
    expect(prefs.containsKey('qa_sandbox_lifetime_entitlement_v2'), isFalse);
    expect(gateway.buys, 0);
    expect(gateway.completions, 0);

    gateway.offline = false;
    await controller.restore();
    await _flushAsyncWork();

    expect(c.read(purchaseControllerProvider).flowStatus,
        PurchaseFlowStatus.restored);
    expect(c.read(purchaseControllerProvider).awaitingPayment, isFalse);
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);
    expect(gateway.restores, 2);
    expect(gateway.completionKeys, ['restore-1']);
  });

  test('explicit QA revocation clears only sandbox cache and stays revoked',
      () async {
    SharedPreferences.setMockInitialValues({
      'qa_sandbox_lifetime_entitlement_v2': true,
      'qa_sandbox_lifetime_verified_at_v2': '2026-12-19T00:00:00Z',
      'unrelated_recipe_fixture': 'preserve',
    });
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()..offline = true;
    final c = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(c.dispose);
    final entitlement = c.read(entitlementProvider.notifier);
    expect(c.read(entitlementProvider).plan, AppPlan.lifetime);

    await entitlement.clearCachedForQa();

    expect(c.read(entitlementProvider).plan, AppPlan.free);
    expect(prefs.containsKey('qa_sandbox_lifetime_entitlement_v2'), isFalse);
    expect(prefs.containsKey('qa_sandbox_lifetime_verified_at_v2'), isFalse);
    expect(prefs.getString('unrelated_recipe_fixture'), 'preserve');
    final restarted = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(restarted.dispose);
    expect(restarted.read(entitlementProvider).plan, AppPlan.free);
    expect(restarted.read(productLimitsProvider).canRequestAds, isFalse);
    expect(gateway.completions, 0);
  });

  test('invalid sandbox receipt cannot grant entitlement', () async {
    final prefs = await SharedPreferences.getInstance();
    final gateway = _FakePurchaseGateway()..validReceipt = false;
    final container = _container(
      prefs: prefs,
      gateway: gateway,
      sandboxVerification: true,
    );
    addTearDown(container.dispose);

    container.read(purchaseControllerProvider);
    await _flushAsyncWork();

    await container
        .read(purchaseControllerProvider.notifier)
        .buyLifetime();
    await _flushAsyncWork();

    expect(container.read(entitlementProvider).plan, AppPlan.free);
    expect(
      container.read(purchaseControllerProvider).flowStatus,
      PurchaseFlowStatus.verificationFailed,
    );
    expect(gateway.completions, 0);
  });
}
