import 'dart:convert';

const maximumMenuPricePaise = 10000000;
const maximumMenuPathId = 4294967295;

final class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.pricePaise,
    required this.active,
  });

  factory MenuItem.decode(Object? data) {
    if (data
        case {
          'id': final int id,
          'name': final String name,
          'price_paise': final int price,
          'active': final int active,
          'created_at': final String createdAt,
        }
        when id > 0 &&
            name.trim().isNotEmpty &&
            price >= 0 &&
            (active == 0 || active == 1) &&
            DateTime.tryParse(createdAt)?.isUtc == true) {
      return MenuItem(
        id: id,
        name: name,
        pricePaise: price,
        active: active == 1,
      );
    }
    throw const FormatException('Invalid menu item');
  }

  final int id;
  final String name;
  final int pricePaise;
  final bool active;
}

final class MenuDraft {
  const MenuDraft({
    required this.name,
    required this.pricePaise,
    this.active = true,
  });

  final String name;
  final int pricePaise;
  final bool active;

  Map<String, Object> toCreate() => {
    'name': name.trim(),
    'price_paise': pricePaise,
  };

  Map<String, Object> changesFrom(MenuItem original) => {
    if (name.trim() != original.name.trim()) 'name': name.trim(),
    if (pricePaise != original.pricePaise) 'price_paise': pricePaise,
    if (active != original.active) 'active': active ? 1 : 0,
  };
}

String? menuNameError(String value) {
  final name = value.trim();
  if (name.isEmpty) return 'Enter an item name.';
  if (utf8.encode(name).length > 100) return 'Use at most 100 UTF-8 bytes.';
  return null;
}

int? parseRupees(String value) {
  final text = value.trim();
  if (!RegExp(r'^(?:[0-9]+(?:\.[0-9]{1,2})?|\.[0-9]{1,2})$').hasMatch(text)) {
    return null;
  }
  final parts = text.split('.');
  final whole = int.tryParse(parts.first.isEmpty ? '0' : parts.first);
  // Bound the whole part before multiplication to avoid integer overflow.
  if (whole == null || whole > maximumMenuPricePaise ~/ 100) return null;
  final fraction = parts.length == 1
      ? 0
      : int.parse(parts.last.padRight(2, '0'));
  final paise = whole * 100 + fraction;
  return paise <= maximumMenuPricePaise ? paise : null;
}

String menuPriceInput(int paise) =>
    '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';

String formatMenuPrice(int paise) {
  final parts = menuPriceInput(paise).split('.');
  final rupees = parts.first;
  if (rupees.length <= 3) return '₹$rupees.${parts.last}';
  final split = rupees.length - 3;
  final leading = rupees
      .substring(0, split)
      .replaceAllMapped(RegExp(r'\B(?=(?:\d{2})+$)'), (_) => ',');
  return '₹$leading,${rupees.substring(split)}.${parts.last}';
}
