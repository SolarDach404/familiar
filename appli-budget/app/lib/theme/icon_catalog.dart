import 'package:flutter/material.dart';

/// Icônes disponibles pour les catégories et comptes, classées par thème.
/// La clé texte est ce qui est enregistré en base.
class IconGroup {
  const IconGroup(this.label, this.icons);
  final String label;
  final Map<String, IconData> icons;
}

const iconGroups = <IconGroup>[
  IconGroup('Maison', {
    'home': Icons.home_rounded,
    'apartment': Icons.apartment_rounded,
    'bed': Icons.bed_rounded,
    'chair': Icons.chair_rounded,
    'bolt': Icons.bolt_rounded,
    'water': Icons.water_drop_rounded,
    'fire': Icons.local_fire_department_rounded,
    'wifi': Icons.wifi_rounded,
    'phone': Icons.smartphone_rounded,
    'tools': Icons.handyman_rounded,
    'cleaning': Icons.cleaning_services_rounded,
    'plant': Icons.yard_rounded,
    'key': Icons.key_rounded,
    'laundry': Icons.local_laundry_service_rounded,
  }),
  IconGroup('Transport', {
    'transport': Icons.directions_bus_rounded,
    'car': Icons.directions_car_rounded,
    'fuel': Icons.local_gas_station_rounded,
    'ev': Icons.ev_station_rounded,
    'train': Icons.train_rounded,
    'tram': Icons.tram_rounded,
    'bike': Icons.pedal_bike_rounded,
    'scooter': Icons.electric_scooter_rounded,
    'taxi': Icons.local_taxi_rounded,
    'plane': Icons.flight_rounded,
    'parking': Icons.local_parking_rounded,
    'garage': Icons.car_repair_rounded,
  }),
  IconGroup('Nourriture', {
    'products': Icons.shopping_basket_rounded,
    'cart': Icons.shopping_cart_rounded,
    'cafe': Icons.local_cafe_rounded,
    'restaurant': Icons.restaurant_rounded,
    'fastfood': Icons.fastfood_rounded,
    'pizza': Icons.local_pizza_rounded,
    'bakery': Icons.bakery_dining_rounded,
    'bar': Icons.local_bar_rounded,
    'wine': Icons.wine_bar_rounded,
    'icecream': Icons.icecream_rounded,
    'pot': Icons.soup_kitchen_rounded,
    'delivery': Icons.delivery_dining_rounded,
  }),
  IconGroup('Loisirs', {
    'sport': Icons.fitness_center_rounded,
    'movie': Icons.movie_rounded,
    'music': Icons.music_note_rounded,
    'game': Icons.sports_esports_rounded,
    'book': Icons.menu_book_rounded,
    'travel': Icons.luggage_rounded,
    'beach': Icons.beach_access_rounded,
    'camera': Icons.photo_camera_rounded,
    'palette': Icons.palette_rounded,
    'stadium': Icons.stadium_rounded,
    'hiking': Icons.hiking_rounded,
    'pool': Icons.pool_rounded,
    'tv': Icons.live_tv_rounded,
    'party': Icons.celebration_rounded,
  }),
  IconGroup('Santé', {
    'heart': Icons.favorite_rounded,
    'health': Icons.local_hospital_rounded,
    'pharmacy': Icons.medication_rounded,
    'doctor': Icons.medical_services_rounded,
    'dentist': Icons.health_and_safety_rounded,
    'eye': Icons.visibility_rounded,
    'spa': Icons.spa_rounded,
    'beauty': Icons.face_retouching_natural_rounded,
    'haircut': Icons.content_cut_rounded,
    'psychology': Icons.psychology_rounded,
  }),
  IconGroup('Argent', {
    'bank': Icons.account_balance_rounded,
    'cards': Icons.credit_card_rounded,
    'cash': Icons.payments_rounded,
    'wallet': Icons.account_balance_wallet_rounded,
    'money': Icons.attach_money_rounded,
    'euro': Icons.euro_rounded,
    'savings': Icons.savings_rounded,
    'prepaid': Icons.work_rounded,
    'briefcase': Icons.business_center_rounded,
    'payment': Icons.point_of_sale_rounded,
    'bill': Icons.receipt_long_rounded,
    'tax': Icons.request_quote_rounded,
    'invest': Icons.trending_up_rounded,
    'crypto': Icons.currency_bitcoin_rounded,
    'return': Icons.undo_rounded,
    'insurance': Icons.shield_rounded,
    'loan': Icons.handshake_rounded,
  }),
  IconGroup('Famille & achats', {
    'family': Icons.family_restroom_rounded,
    'child': Icons.child_care_rounded,
    'pets': Icons.pets_rounded,
    'education': Icons.school_rounded,
    'present': Icons.card_giftcard_rounded,
    'purse': Icons.shopping_bag_rounded,
    'clothes': Icons.checkroom_rounded,
    'shoes': Icons.ice_skating_rounded,
    'electronics': Icons.devices_rounded,
    'subscription': Icons.autorenew_rounded,
    'charity': Icons.volunteer_activism_rounded,
    'mail': Icons.mail_rounded,
    'print': Icons.print_rounded,
    'baby': Icons.stroller_rounded,
  }),
  IconGroup('Divers', {
    'category': Icons.category_rounded,
    'other': Icons.more_horiz_rounded,
    'star': Icons.star_rounded,
    'tag': Icons.sell_rounded,
    'flag': Icons.flag_rounded,
    'build': Icons.build_rounded,
    'work': Icons.work_outline_rounded,
    'cloud': Icons.cloud_rounded,
    'code': Icons.code_rounded,
    'event': Icons.event_rounded,
  }),
];

final Map<String, IconData> allIcons = {
  for (final g in iconGroups) ...g.icons,
};

IconData iconFor(String key) => allIcons[key] ?? Icons.category_rounded;

/// Mots-clés de recherche (français) par icône.
String iconSearchText(String key) {
  for (final g in iconGroups) {
    if (g.icons.containsKey(key)) return '$key ${g.label}'.toLowerCase();
  }
  return key;
}
