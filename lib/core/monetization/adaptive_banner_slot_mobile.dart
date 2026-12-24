import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ads_config.dart';
import 'ads_consent_controller.dart';
import 'banner_request_epoch.dart';
import 'entitlement_provider.dart';

/// Adapted from World Days' epoch-protected large adaptive banner.
class AdaptiveBannerSlot extends ConsumerStatefulWidget {
  const AdaptiveBannerSlot({super.key, required this.active});
  final bool active;

  @override
  ConsumerState<AdaptiveBannerSlot> createState() => _BannerState();
}

class _BannerState extends ConsumerState<AdaptiveBannerSlot>
    with WidgetsBindingObserver {
  final _epoch = BannerRequestEpoch();
  BannerAd? _ad;
  AdSize? _size;
  bool _loaded = false;
  bool _loading = false;
  int? _attemptedWidth;
  int _width = 0;
  bool _foreground = true;

  bool get _eligible => mounted && widget.active && _foreground &&
      adsQaEnabled && ref.read(adsQaEnabledProvider) &&
      (ModalRoute.of(context)?.isCurrent ?? false) &&
      ref.read(productLimitsProvider).canRequestAds;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    setState(() {
      _foreground = state == AppLifecycleState.resumed;
      if (!_foreground) _clear();
    });
  }

  void _clear() {
    _epoch.invalidate();
    final old = _ad;
    _ad = null;
    _size = null;
    _loaded = false;
    _loading = false;
    _attemptedWidth = null;
    if (old != null) unawaited(old.dispose());
  }

  bool _valid(int generation, int width) =>
      _epoch.isCurrent(generation) && _eligible && width == _width;

  Future<void> _load(int width) async {
    if (!_eligible || width <= 0 || _loading ||
        _attemptedWidth == width) {
      return;
    }
    _clear();
    _attemptedWidth = width;
    _loading = true;
    final generation = _epoch.begin();
    try {
      final ready = await ref.read(adsConsentControllerProvider.notifier)
          .initializeForRequest();
      if (!ready || !_valid(generation, width)) return;
      final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
      if (size == null || !_valid(generation, width)) return;
      final banner = BannerAd(
        adUnitId: androidTestBannerId,
        size: size,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!_valid(generation, width) || !identical(ad, _ad)) return;
            setState(() => _loaded = true);
          },
          onAdFailedToLoad: (ad, error) {
            if (!_epoch.isCurrent(generation) || !mounted ||
                !identical(ad, _ad)) {
              return;
            }
            setState(() {
              _ad = null;
              _loaded = false;
              _size = null;
            });
            unawaited(ad.dispose());
          },
        ),
      );
      if (!_valid(generation, width)) {
        await banner.dispose();
        return;
      }
      // Reserve the provider-sized slot before load, not on impression.
      setState(() {
        _ad = banner;
        _size = size;
      });
      if (_valid(generation, width)) await banner.load();
    } catch (_) {
      if (mounted && _epoch.isCurrent(generation)) {
        setState(() {
          _clear();
          _attemptedWidth = width;
        });
      }
    } finally {
      if (_epoch.isCurrent(generation)) _loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final allowed = ref.watch(productLimitsProvider).canRequestAds;
    final enabled = ref.watch(adsQaEnabledProvider);
    final current = ModalRoute.of(context)?.isCurrent ?? false;
    if (!allowed || !enabled || !adsQaEnabled || !widget.active ||
        !current || !_foreground) {
      _clear();
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(builder: (context, constraints) {
        final width = constraints.maxWidth.floor();
        if (_width != width) {
          _clear();
          _width = width;
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _width == width) unawaited(_load(width));
        });
        final size = _size;
        final ad = _ad;
        if (size == null || ad == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Center(
            child: SizedBox(
              width: size.width.toDouble(),
              height: size.height.toDouble(),
              child: _loaded ? AdWidget(ad: ad) : const SizedBox.shrink(),
            ),
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clear();
    super.dispose();
  }
}
