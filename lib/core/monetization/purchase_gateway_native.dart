import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';

import 'purchase_gateway.dart';

PurchaseGateway createPurchaseGateway() => NativePurchaseGateway();

class NativePurchaseGateway implements PurchaseGateway {
  NativePurchaseGateway() {
    _subscription = _iap.purchaseStream.listen(
      _handlePurchases,
      onError: (Object error, StackTrace stackTrace) {
        _events.addError(error, stackTrace);
      },
    );
  }

  final InAppPurchase _iap = InAppPurchase.instance;
  final StreamController<StorePurchaseEvent> _events =
      StreamController<StorePurchaseEvent>.broadcast();
  final Map<String, PurchaseDetails> _pendingCompletion = {};

  StreamSubscription<List<PurchaseDetails>>? _subscription;
  ProductDetails? _loadedProduct;

  @override
  bool get isSupported => true;

  @override
  Stream<StorePurchaseEvent> get events => _events.stream;

  @override
  Future<StoreOffer?> loadOffer(String productId) async {
    if (productId.trim().isEmpty || !await _iap.isAvailable()) {
      return null;
    }

    final response = await _iap.queryProductDetails({productId});
    ProductDetails? product;
    for (final candidate in response.productDetails) {
      if (candidate.id == productId) {
        product = candidate;
        break;
      }
    }

    _loadedProduct = product;
    if (product == null) {
      return null;
    }

    return StoreOffer(
      productId: product.id,
      title: product.title,
      description: product.description,
      price: product.price,
    );
  }

  @override
  Future<bool> buyNonConsumable() async {
    final product = _loadedProduct;
    if (product == null) {
      return false;
    }

    return _iap.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: product),
    );
  }

  @override
  Future<void> restorePurchases() {
    return _iap.restorePurchases();
  }

  @override
  Future<void> completePurchase(String transactionKey) async {
    final purchase = _pendingCompletion[transactionKey];
    if (purchase != null && purchase.pendingCompletePurchase) {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final platform = InAppPurchasePlatform.instance;
        if (platform is! InAppPurchaseAndroidPlatform) {
          throw StateError('Android billing adapter unavailable');
        }
        final result = await platform.completePurchase(purchase);
        if (result.responseCode != BillingResponse.ok) {
          throw StateError('Android acknowledgement unsuccessful');
        }
      } else {
        await _iap.completePurchase(purchase);
      }
      _pendingCompletion.remove(transactionKey);
    }
  }

  void _handlePurchases(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      final native = purchase is GooglePlayPurchaseDetails
          ? purchase.billingClientPurchase
          : null;
      var status = switch (purchase.status) {
        PurchaseStatus.pending => StorePurchaseStatus.pending,
        PurchaseStatus.purchased => StorePurchaseStatus.purchased,
        PurchaseStatus.restored => StorePurchaseStatus.restored,
        PurchaseStatus.canceled => StorePurchaseStatus.canceled,
        PurchaseStatus.error => StorePurchaseStatus.error,
      };
      if (status == StorePurchaseStatus.purchased ||
          status == StorePurchaseStatus.restored) {
        // The Android adapter relabels restore results as restored even when
        // their underlying BillingClient purchase is pending. Only PURCHASED
        // owns the product; a token by itself is not purchase confirmation.
        if (native != null) {
          status = switch (native.purchaseState) {
            PurchaseStateWrapper.purchased =>
              native.purchaseToken.trim().isNotEmpty ? status : StorePurchaseStatus.error,
            PurchaseStateWrapper.pending => StorePurchaseStatus.pending,
            PurchaseStateWrapper.unspecified_state => StorePurchaseStatus.error,
          };
        } else if (defaultTargetPlatform == TargetPlatform.android) {
          status = StorePurchaseStatus.error;
        }
      }

      // Order IDs can be empty, especially around pending transitions. The
      // Play token is stable across deliveries of the same transaction. Keep
      // it in memory only, and never surface it in errors or logs.
      final key = native != null && native.purchaseToken.trim().isNotEmpty
          ? 'play:${native.purchaseToken}'
          : (purchase.purchaseID?.trim().isNotEmpty ?? false)
              ? purchase.purchaseID!
              : '${purchase.productID}:${purchase.transactionDate ?? 'no-date'}:'
                  '${identityHashCode(purchase)}';
      final owned = status == StorePurchaseStatus.purchased ||
          status == StorePurchaseStatus.restored;
      final needsCompletion = owned && purchase.pendingCompletePurchase;
      if (needsCompletion) {
        _pendingCompletion[key] = purchase;
      } else if (owned) {
        _pendingCompletion.remove(key);
      }

      _events.add(
        StorePurchaseEvent(
          transactionKey: key,
          productId: purchase.productID,
          status: status,
          verificationData: purchase.verificationData.serverVerificationData,
          verificationSource: purchase.verificationData.source,
          needsCompletion: needsCompletion,
          errorMessage: status == StorePurchaseStatus.error
              ? 'store_event_not_owned'
              : null,
        ),
      );
    }
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    await _events.close();
    _pendingCompletion.clear();
  }
}
