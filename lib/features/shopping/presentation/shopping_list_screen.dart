import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/decorative_characters/decorative_character_registry.dart';
import '../../../core/decorative_characters/decorative_character_stage.dart';
import '../../../core/theme/app_design_tokens.dart';
import '../../../core/widgets/app_empty_state.dart';
import '../../../l10n/app_localizations.dart';
import '../application/shopping_provider.dart';

class ShoppingListScreen extends ConsumerWidget {
  const ShoppingListScreen({super.key});

  String _categoryLabel(AppLocalizations l10n, String category) => switch (category) {
    'produce' => l10n.shoppingCategoryProduce,
    'protein' => l10n.shoppingCategoryProtein,
    'dairy' => l10n.shoppingCategoryDairy,
    'pantry' => l10n.shoppingCategoryPantry,
    _ => l10n.shoppingCategoryOther,
  };

  int _categoryRank(String category) => switch (category) {
    'produce' => 0,
    'protein' => 1,
    'dairy' => 2,
    'pantry' => 3,
    _ => 4,
  };


  Future<void> _showAddDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _AddShoppingItemDialog(),
    );
    if (!context.mounted || result == null) return;
    ref.read(shoppingProvider.notifier).addManual(result, l10n.manualItemSource);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final items = ref.watch(shoppingProvider);
    final hasBought = items.any((item) => item.isBought);
    final ordered = [...items]..sort((a, b) {
      final categoryOrder = _categoryRank(a.category).compareTo(_categoryRank(b.category));
      if (categoryOrder != 0) return categoryOrder;
      if (a.isBought != b.isBought) return a.isBought ? 1 : -1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddDialog(context, ref),
        icon: const Icon(Icons.add),
        label: Text(l10n.addItem),
      ),
      body: items.isEmpty
          ? AppEmptyState(
              icon: Icons.shopping_basket_outlined,
              title: l10n.shoppingEmptyTitle,
              body: l10n.shoppingEmptyBody,
              decoration: const DecorativeCharacterStage(
                slot: DecorativeSlot.shoppingEmpty,
                size: 132,
              ),
            )
          : Column(
              children: [
                if (hasBought)
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.medium,
                        AppSpacing.small,
                        AppSpacing.medium,
                        0,
                      ),
                      child: TextButton.icon(
                        onPressed: () {
                          ref.read(shoppingProvider.notifier).clearBought();
                        },
                        icon: const Icon(Icons.delete_sweep_outlined),
                        label: Text(l10n.clearBought),
                      ),
                    ),
                  ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.medium,
                      AppSpacing.small,
                      AppSpacing.medium,
                      96,
                    ),
                    itemCount: ordered.length,
                    itemBuilder: (context, index) {
                      final item = ordered[index];
                      final showHeading = index == 0 || ordered[index - 1].category != item.category;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showHeading)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
                              child: Text(_categoryLabel(l10n, item.category),
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                )),
                            ),
                          Padding(
                        padding: const EdgeInsets.only(
                          bottom: AppSpacing.small,
                        ),
                        child: Dismissible(
                          key: ValueKey(item.id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) {
                            ref.read(shoppingProvider.notifier).remove(item.id);
                          },
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(
                              right: AppSpacing.large,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(
                                AppRadii.container,
                              ),
                            ),
                            child: Icon(
                              Icons.delete_outline,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onErrorContainer,
                            ),
                          ),
                          child: Card(
                            elevation: 0,
                            clipBehavior: Clip.antiAlias,
                            color: item.isBought
                                ? Theme.of(context).colorScheme.surfaceContainerLow
                                : Theme.of(context).colorScheme.surfaceContainerHigh,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadii.card),
                            ),
                            child: CheckboxListTile(
                              value: item.isBought,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(
                                item.displayText,
                                style: TextStyle(
                                  decoration: item.isBought
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(item.recipeSource),
                              secondary: PopupMenuButton<String>(
                                tooltip: l10n.shoppingChangeCategory,
                                icon: const Icon(Icons.tune_rounded),
                                initialValue: item.category,
                                onSelected: (category) => ref.read(shoppingProvider.notifier).setCategory(item.id, category),
                                itemBuilder: (_) => [
                                  for (final category in const ['produce', 'protein', 'dairy', 'pantry', 'other'])
                                    PopupMenuItem(value: category, child: Text(_categoryLabel(l10n, category))),
                                ],
                              ),
                              onChanged: (_) {
                                ref
                                    .read(shoppingProvider.notifier)
                                    .toggle(item.id);
                              },
                            ),
                          ),
                        ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

/// The route owns its input controller and returns at most one result.
/// showDialog's result can complete before the exit animation disposes
/// its TextField, so the calling screen must not dispose the controller.
class _AddShoppingItemDialog extends StatefulWidget {
  const _AddShoppingItemDialog();

  @override
  State<_AddShoppingItemDialog> createState() => _AddShoppingItemDialogState();
}

class _AddShoppingItemDialogState extends State<_AddShoppingItemDialog> {
  final _controller = TextEditingController();
  bool _finished = false;

  bool get _canFinish =>
      mounted && !_finished && ModalRoute.of(context)?.isCurrent == true;

  void _submit(String value) {
    if (!_canFinish) return;
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    // The IME and the button can both deliver a callback before teardown.
    _finished = true;
    Navigator.of(context).pop(trimmed);
  }

  void _cancel() {
    if (!_canFinish) return;
    _finished = true;
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.addIngredientTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(hintText: l10n.addIngredientHint),
        onSubmitted: _submit,
      ),
      actions: [
        TextButton(onPressed: _cancel, child: Text(l10n.cancel)),
        FilledButton(
          onPressed: () {
            if (_canFinish) _submit(_controller.text);
          },
          child: Text(l10n.addItem),
        ),
      ],
    );
  }
}
