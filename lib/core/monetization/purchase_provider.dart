import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'entitlement.dart';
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
    this.awaitingPayment = false,
    this.storeActionInProgress = false,
  });

  final PurchaseAvailability availability;
  final PurchaseFlowStatus flowStatus;
  final StoreOffer? offer;
  final String? message;
  final bool awaitingPayment;
  final bool storeActionInProgress;

  bool get canRestore =>
      !storeActionInProgress &&
      availability != PurchaseAvailability.disabled &&
      availability != PurchaseAvailability.verificationUnavailable &&
      (flowStatus != PurchaseFlowStatus.pending || awaitingPayment);

  bool get canBuy =>
      !storeActionInProgress &&
      !awaitingPayment &&
      availability == PurchaseAvailability.ready &&
      offer != null &&
      flowStatus != PurchaseFlowStatus.pending;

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
    bool? awaitingPayment,
    bool? storeActionInProgress,
  }) {
    return PurchaseState(
      availability: availability ?? this.availability,
      flowStatus: flowStatus ?? this.flowStatus,
      offer: clearOffer ? null : (offer ?? this.offer),
      message: clearMessage ? null : (message ?? this.message),
      awaitingPayment: awaitingPayment ?? this.awaitingPayment,
      storeActionInProgress: storeActionInProgress ?? this.storeActionInProgress,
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
  final Set<String> _processingDelivery = {};
  final Set<String> _deliveredTransactions = {};
  final Set<String> _deliveredAwaitingCompletion = {};
  final Map<String, Future<void>> _completionInFlight = {};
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
          message: 'store_stream_failed',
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
    if (gateway == null || !state.canBuy) {
      return;
    }

    state = state.copyWith(
      flowStatus: PurchaseFlowStatus.pending,
      storeActionInProgress: true,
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
    } catch (_) {
      state = state.copyWith(
        flowStatus: PurchaseFlowStatus.error,
        message: 'purchase_launch_failed',
      );
    } finally {
      state = state.copyWith(storeActionInProgress: false);
    }
  }

  Future<void> restore() async {
    final gateway = _gateway;
    if (gateway == null || !state.canRestore) {
      return;
    }

    state = state.copyWith(
      flowStatus: PurchaseFlowStatus.pending,
      storeActionInProgress: true,
      clearMessage: true,
    );

    try {
      await _retryDeliveredCompletions(gateway);
      await gateway.restorePurchases();
      if (state.flowStatus == PurchaseFlowStatus.pending &&
          !state.awaitingPayment) {
        state = state.copyWith(flowStatus: PurchaseFlowStatus.idle);
      }
    } catch (_) {
      state = state.copyWith(
        flowStatus: PurchaseFlowStatus.error,
        message: 'purchase_restore_failed',
      );
    } finally {
      state = state.copyWith(storeActionInProgress: false);
    }
  }

  // Retry only transactions whose entitlement delivery already succeeded.
  // Never acknowledge a rejected receipt or a failed persistence operation.
  Future<void> _retryDeliveredCompletions(PurchaseGateway gateway) async {
    if (_completionRetryRunning) return;
    _completionRetryRunning = true;
    try {
      for (final key in _deliveredAwaitingCompletion.toList()) {
        await _completeDelivered(gateway, key);
      }
    } finally {
      _completionRetryRunning = false;
    }
  }

  /// Event delivery and a manual Restore can both retry the same acknowledgement.
  Future<void> _completeDelivered(PurchaseGateway gateway, String key) {
    if (!_deliveredAwaitingCompletion.contains(key)) return Future.value();
    return _completionInFlight.putIfAbsent(key, () async {
      try {
        await Future<void>.sync(() => gateway.completePurchase(key));
        _deliveredAwaitingCompletion.remove(key);
      } finally {
        _completionInFlight.remove(key);
      }
    });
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
        // A stale event cannot re-open a completed transaction.
        if (_deliveredTransactions.contains(event.transactionKey)) return;
        state = state.copyWith(
          flowStatus: PurchaseFlowStatus.pending,
          awaitingPayment: true,
          clearMessage: true,
        );
        return;
      case StorePurchaseStatus.canceled:
        state = state.copyWith(
          flowStatus: PurchaseFlowStatus.canceled,
          awaitingPayment: false,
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
        final key = event.transactionKey;
        if (!_processingDelivery.add(key)) return;
        try {
          final verifier = ref.read(purchaseVerifierProvider);
          if (!await verifier.verify(event)) {
            state = state.copyWith(
              flowStatus: PurchaseFlowStatus.verificationFailed,
              clearMessage: true,
            );
            return;
          }
          final firstDelivery = !_deliveredTransactions.contains(key);
          if (firstDelivery ||
              ref.read(entitlementProvider).plan != AppPlan.lifetime) {
            await ref.read(entitlementProvider.notifier).grantVerifiedLifetime(
                  verifiedAt: DateTime.now().toUtc(),
                );
            _deliveredTransactions.add(key);
            // Google Play: acknowledge only after successful fulfillment.
            if (firstDelivery && event.needsCompletion) {
              _deliveredAwaitingCompletion.add(key);
            }
          }
          await _completeDelivered(gateway, key);
          state = state.copyWith(
            flowStatus: event.status == StorePurchaseStatus.restored
                ? PurchaseFlowStatus.restored
                : PurchaseFlowStatus.purchased,
            awaitingPayment: false,
            clearMessage: true,
          );
        } catch (_) {
          // No purchase tokens or provider exception contents in UI/logs.
          state = state.copyWith(
            flowStatus: PurchaseFlowStatus.error,
            message: 'purchase_processing_failed',
          );
        } finally {
          _processingDelivery.remove(key);
        }
        return;
    }
  }
}

final purchaseControllerProvider =
    NotifierProvider<PurchaseController, PurchaseState>(
  PurchaseController.new,
);
