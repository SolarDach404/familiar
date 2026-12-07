/// Correspondance icône de l'ancienne appli → icône Material de cette appli
/// (clés de `lib/features/categories/icon_catalog.dart`).
///
/// Modifiable : change la valeur à droite pour choisir une autre icône.
/// Après l'import, chaque icône reste modifiable dans l'écran Catégories.
const legacyIconMap = <String, String>{
  // Catégories
  'heart': 'favorite',
  'purse': 'shopping_bag',
  'home': 'home',
  'cafe': 'restaurant',
  'education': 'school',
  'present': 'card_giftcard',
  'products': 'shopping_cart',
  'family': 'family_restroom',
  'sport': 'fitness_center',
  'transport': 'directions_bus',
  'other': 'more_horiz',
  'prepaid': 'payments',
  'bank': 'account_balance',
  'bill': 'receipt_long',
  'briefcase': 'work',
  'return': 'undo',
  'money': 'attach_money',
  'payment': 'credit_card',
  'pot': 'savings',
  // Comptes
  'cards': 'credit_card',
  'cash': 'payments',
};

String mapLegacyIcon(String legacy, {String fallback = 'category'}) => legacyIconMap[legacy] ?? fallback;
