import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'entitlement_provider.dart';
import 'purchase_config.dart';
import 'purchase_gateway.dart';
import 'purchase_gateway_factory.dart';
import 'purchase_verifier.dart';

export 'purchase_config.dart' show purchaseConfigProvider;

enum PurchaseAvailability {
  disabled,
  verificationUnavailable,
  loading,
  unavailable,
  ready,
}

enum PurchaseFlowStatus {
  idle,
  pending,
  purchased,
  restored,
  canceled,
  verificationFailed,
  error,
}

class PurchaseState {
  const PurchaseState({
    required this.availability,
    required this.flowStatus,
    this.offer,
    this.message,
  });

  final PurchaseAvailability availability;
  final PurchaseFlowStatus flowStatus;
  final StoreOffer? offer;
  final String? message;

  static const disabled = PurchaseState(
    availability: PurchaseAvailability.disabled,
    flowStatus: PurchaseFlowStatus.idle,
  );

  static const loading = PurchaseState(
    availability: PurchaseAvailability.loading,
    flowStatus: PurchaseFlowStatus.idle,
  );

  PurchaseState copyWith({
    PurchaseAvailability? availability,
    PurchaseFlowStatus? flowStatus,
    StoreOffer? offer,
    bool clearOffer = false,
    String? message,
    bool clearMessage = false,
  }) {
    return PurchaseState(
      availability: availability ?? this.availability,
      flowStatus: flowStatus ?? this.flowStatus,
      offer: clearOffer ? null : (offer ?? this.offer),
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

final purchaseGatewayProvider = Provider<PurchaseGateway>((ref) {
  final gateway = createPurchaseGateway();
  ref.onDispose(() {
    unawaited(gateway.dispose());
  });
  return gateway;
});

final purchaseVerifierProvider = Provider<PurchaseVerifier>((ref) {
  final config = ref.watch(purchaseConfigProvider);
  return SandboxPurchaseVerifier(
    enabled: config.sandboxVerification,
    expectedProductId: config.lifetimeProductId,
  );
});

class PurchaseController extends Notifier<PurchaseState> {
  StreamSubscription<StorePurchaseEvent>? _subscription;
  PurchaseGateway? _gateway;
  PurchaseRuntimeConfig? _config;
  final Set<String> _deliveredAwaitingCompletion = {};
  bool _completionRetryRunning = false;

  @override
  PurchaseState build() {
    final config = ref.watch(purchaseConfigProvider);
    _config = config;

    if (!config.billingEnabled) {
      return PurchaseState.disabled;
    }

    final verifier = ref.watch(purchaseVerifierProvider);
    if (!verifier.isReady) {
      return const PurchaseState(
        availability: PurchaseAvailability.verificationUnavailable,
        flowStatus: PurchaseFlowStatus.idle,
      );
    }

    final gateway = ref.watch(purchaseGatewayProvider);
    _gateway = gateway;

    if (!gateway.isSupported) {
      return const PurchaseState(
        availability: PurchaseAvailability.unavailable,
        flowStatus: PurchaseFlowStatus.idle,
      );
    }

    _subscription = gateway.events.listen(
      _handleEvent,
      onError: (Object error, StackTrace stackTrace) {
        state = state.copyWith(
          flowStatus: PurchaseFlowStatus.error,
          message: error.toString(),
        );
      },
    );

    ref.onDispose(() {
      unawaited(_subscription?.cancel());
    });

    unawaited(_loadOffer(gateway, config));
    return PurchaseState.loading;
  }

  Future<void> _loadOffer(
    PurchaseGateway gateway,
    PurchaseRuntimeConfig config,
  ) async {
    try {
      final offer = await gateway.loadOffer(config.lifetimeProductId);
      state = state.copyWith(
        availability: offer == null
            ? PurchaseAvailability.unavailable
            : PurchaseAvailability.ready,
        offer: offer,
        clearOffer: offer == null,
      );
    } catch (_) {
      state = state.copyWith(
        availability: PurchaseAvailability.unavailable,
        clearOffer: true,
      );
    }
  }

  Future<void> buyLifetime() async {
    final gateway = _gateway;
    if (gateway == null ||
        state.availability != PurchaseAvailability.ready ||
        state.offer == null ||
        state.flowStatus == PurchaseFlowStatus.pending) {
      return;
    }

    state = state.copyWith(
      flowStatus: PurchaseFlowStatus.pending,
      clearMessage: true,
    );

    try {
      final started = await gateway.buyNonConsumable();
      if (!started) {
        state = state.copyWith(
          flowStatus: PurchaseFlowStatus.error,
          message: 'purchase_not_started',
        );
      }
    } catch (error) {
      state = state.copyWith(
        flowStatus: PurchaseFlowStatus.error,
        message: error.toString(),
      );
    }
  }

  Future<void> restore() async {
    final gateway = _gateway;
    if (gateway == null ||
        state.availability == PurchaseAvailability.disabled ||
        state.availability == PurchaseAvailability.verificationUnavailable ||
        state.flowStatus == PurchaseFlowStatus.pending) {
      return;
    }

    state = state.copyWith(
      flowStatus: PurchaseFlowStatus.pending,
      clearMessage: true,
    );

    try {
      await _retryDeliveredCompletions(gateway);
      await gateway.restorePurchases();
      if (state.flowStatus == PurchaseFlowStatus.pending) {
        state = state.copyWith(flowStatus: PurchaseFlowStatus.idle);
      }
    } catch (error) {
      state = state.copyWith(
        flowStatus: PurchaseFlowStatus.error,
        message: error.toString(),
      );
    }
  }

  // Retry only transactions whose entitlement delivery already succeeded.
  // Never acknowledge a rejected receipt or a failed persistence operation.
  Future<void> _retryDeliveredCompletions(PurchaseGateway gateway) async {
    if (_completionRetryRunning) return;
    _completionRetryRunning = true;
    try {
      for (final key in _deliveredAwaitingCompletion.toList()) {
        await gateway.completePurchase(key);
        _deliveredAwaitingCompletion.remove(key);
      }
    } finally {
      _completionRetryRunning = false;
    }
  }

  Future<void> _handleEvent(StorePurchaseEvent event) async {
    final config = _config;
    final gateway = _gateway;
    if (config == null ||
        gateway == null ||
        !config.billingEnabled || !config.sandboxVerification) {
      return;
    }
    final productlessTerminal = event.productId.isEmpty &&
        state.flowStatus == PurchaseFlowStatus.pending &&
        (event.status == StorePurchaseStatus.canceled ||
            event.status == StorePurchaseStatus.error);
    if (event.productId != config.lifetimeProductId && !productlessTerminal) {
      return;
    }

    switch (event.status) {
      case StorePurchaseStatus.pending:
        state = state.copyWith(
          flowStatus: PurchaseFlowStatus.pending,
          clearMessage: true,
        );
        return;
      case StorePurchaseStatus.canceled:
        state = state.copyWith(
          flowStatus: PurchaseFlowStatus.canceled,
          clearMessage: true,
        );
        return;
      case StorePurchaseStatus.error:
        state = state.copyWith(
          flowStatus: PurchaseFlowStatus.error,
          message: event.errorMessage ?? 'store_error',
        );
        return;
      case StorePurchaseStatus.purchased:
      case StorePurchaseStatus.restored:
        try {
          final verifier = ref.read(purchaseVerifierProvider);
          if (!await verifier.verify(event)) {
            state = state.copyWith(
              flowStatus: PurchaseFlowStatus.verificationFailed,
              clearMessage: true,
            );
            return;
          }
          await ref.read(entitlementProvider.notifier).grantVerifiedLifetime(
                verifiedAt: DateTime.now().toUtc(),
              );
          // Google Play: acknowledge only after successful fulfillment.
          if (event.needsCompletion) {
            _deliveredAwaitingCompletion.add(event.transactionKey);
            await gateway.completePurchase(event.transactionKey);
            _deliveredAwaitingCompletion.remove(event.transactionKey);
          }
          state = state.copyWith(
            flowStatus: event.status == StorePurchaseStatus.restored
                ? PurchaseFlowStatus.restored
                : PurchaseFlowStatus.purchased,
            clearMessage: true,
          );
        } catch (_) {
          // No purchase tokens or provider exception contents in UI/logs.
          state = state.copyWith(
            flowStatus: PurchaseFlowStatus.error,
            message: 'purchase_processing_failed',
          );
        }
        return;
    }
  }
}

final purchaseControllerProvider =
    NotifierProvider<PurchaseController, PurchaseState>(
  PurchaseController.new,
);
