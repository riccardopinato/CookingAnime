import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/shopping_item.dart';
import '../domain/shopping_repository.dart';

class SharedPreferencesShoppingRepository implements ShoppingRepository {
  SharedPreferencesShoppingRepository(this._prefs);

  static const _key = 'shopping_list_items_v1';

  final SharedPreferences _prefs;

  ShoppingItem? _decodeItem(String value) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map<String, dynamic>) return null;
      final item = ShoppingItem.fromJson(decoded);
      // A decoded number may still overflow to infinity; such a row cannot
      // safely be displayed or saved again.
      return item.quantity?.isFinite == false ? null : item;
    } on FormatException {
      return null;
    } on TypeError {
      // A syntactically valid JSON object can contain wrong field types.
      return null;
    }
  }

  @override
  List<ShoppingItem> loadItems() {
    final encoded = _prefs.getStringList(_key) ?? const <String>[];
    return encoded.map(_decodeItem).whereType<ShoppingItem>().toList();
  }

  @override
  Future<void> saveItems(List<ShoppingItem> items) async {
    // Preserve rejected rows verbatim on ordinary edits. They may become
    // readable again after a repair or a future compatible reader. Read them
    // from the existing key each time, so repeated saves do not append another
    // copy of the rejected rows.
    final previous = _prefs.getStringList(_key) ?? const <String>[];
    final encoded = [
      ...items.map((item) => jsonEncode(item.toJson())),
      for (final value in previous)
        if (_decodeItem(value) == null) value,
    ];
    await _prefs.setStringList(_key, encoded);
  }
}
