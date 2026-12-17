import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/monetization/adaptive_banner_slot.dart';
import '../../../core/monetization/ads_consent_controller.dart';

import '../../../core/widgets/responsive_destination_shell.dart';
import '../../../l10n/app_localizations.dart';
import '../../favorites/presentation/favorites_screen.dart';
import '../../recipes/presentation/screens/recipe_list_screen.dart';
import '../../settings/presentation/settings_screen.dart';
import '../../shopping/presentation/shopping_list_screen.dart';

class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;

  bool get _canPresentConsent =>
      mounted &&
      _selectedIndex == 0 &&
      (ModalRoute.isCurrentOf(context) ?? false) &&
      (WidgetsBinding.instance.lifecycleState == null ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _scheduleConsent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_canPresentConsent) {
        unawaited(ref
            .read(adsConsentControllerProvider.notifier)
            .refresh(canPresent: () => _canPresentConsent));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (mounted && state == AppLifecycleState.resumed) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static const _screens = <Widget>[
    RecipeListScreen(),
    FavoritesScreen(),
    ShoppingListScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Depend on route currency so returning from cooking can resume consent.
    if (_canPresentConsent) _scheduleConsent();

    final destinations = <NavigationDestination>[
      NavigationDestination(
        icon: const Icon(Icons.restaurant_menu_outlined),
        selectedIcon: const Icon(Icons.restaurant_menu),
        label: l10n.navRecipes,
      ),
      NavigationDestination(
        icon: const Icon(Icons.favorite_outline),
        selectedIcon: const Icon(Icons.favorite),
        label: l10n.navFavorites,
      ),
      NavigationDestination(
        icon: const Icon(Icons.shopping_bag_outlined),
        selectedIcon: const Icon(Icons.shopping_bag),
        label: l10n.navShopping,
      ),
    ];

    return ResponsiveDestinationShell(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() => _selectedIndex = index);
      },
      destinations: destinations,
      title: l10n.appName,
      actions: [
        IconButton(
          tooltip: l10n.settingsTitle,
          icon: const Icon(Icons.settings_outlined),
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SettingsScreen(),
              ),
            );
          },
        ),
      ],
      body: Column(
        children: [
          AdaptiveBannerSlot(active: _selectedIndex == 0),
          Expanded(child: IndexedStack(
            index: _selectedIndex,
            children: _screens,
          )),
        ],
      ),
    );
  }
}
