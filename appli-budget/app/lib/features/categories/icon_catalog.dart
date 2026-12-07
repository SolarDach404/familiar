import 'package:material_ui/material_ui.dart';

/// Une icône du catalogue : clé stockée en base, icône Material, mots-clés FR pour la recherche.
class CatalogIcon {
  const CatalogIcon(this.key, this.icon, this.words);
  final String key;
  final IconData icon;
  final String words;
}

/// Icônes classées par thème. Pour en ajouter : une ligne ici (clé unique).
const iconGroups = <String, List<CatalogIcon>>{
  'Maison': [
    CatalogIcon('home', Icons.home_rounded, 'maison logement loyer'),
    CatalogIcon('apartment', Icons.apartment_rounded, 'appartement immeuble'),
    CatalogIcon('bed', Icons.bed_rounded, 'lit chambre hotel'),
    CatalogIcon('chair', Icons.chair_rounded, 'meuble salon'),
    CatalogIcon('lightbulb', Icons.lightbulb_rounded, 'électricité lumière energie'),
    CatalogIcon('water_drop', Icons.water_drop_rounded, 'eau'),
    CatalogIcon('local_fire_department', Icons.local_fire_department_rounded, 'chauffage gaz feu'),
    CatalogIcon('wifi', Icons.wifi_rounded, 'internet box'),
    CatalogIcon('phone_iphone', Icons.phone_iphone_rounded, 'téléphone mobile forfait'),
    CatalogIcon('cleaning_services', Icons.cleaning_services_rounded, 'ménage entretien'),
    CatalogIcon('handyman', Icons.handyman_rounded, 'bricolage travaux réparation'),
    CatalogIcon('yard', Icons.yard_rounded, 'jardin plantes'),
    CatalogIcon('local_laundry_service', Icons.local_laundry_service_rounded, 'lessive linge'),
    CatalogIcon('receipt_long', Icons.receipt_long_rounded, 'factures abonnement'),
  ],
  'Transport': [
    CatalogIcon('directions_car', Icons.directions_car_rounded, 'voiture auto'),
    CatalogIcon('directions_bus', Icons.directions_bus_rounded, 'bus transport'),
    CatalogIcon('train', Icons.train_rounded, 'train sncf'),
    CatalogIcon('subway', Icons.subway_rounded, 'métro'),
    CatalogIcon('flight', Icons.flight_rounded, 'avion vol voyage'),
    CatalogIcon('local_gas_station', Icons.local_gas_station_rounded, 'essence carburant'),
    CatalogIcon('ev_station', Icons.ev_station_rounded, 'recharge électrique'),
    CatalogIcon('local_parking', Icons.local_parking_rounded, 'parking stationnement'),
    CatalogIcon('pedal_bike', Icons.pedal_bike_rounded, 'vélo'),
    CatalogIcon('two_wheeler', Icons.two_wheeler_rounded, 'moto scooter'),
    CatalogIcon('local_taxi', Icons.local_taxi_rounded, 'taxi vtc'),
    CatalogIcon('car_repair', Icons.car_repair_rounded, 'garage réparation'),
  ],
  'Nourriture': [
    CatalogIcon('shopping_cart', Icons.shopping_cart_rounded, 'courses supermarché'),
    CatalogIcon('restaurant', Icons.restaurant_rounded, 'restaurant repas'),
    CatalogIcon('local_cafe', Icons.local_cafe_rounded, 'café'),
    CatalogIcon('fastfood', Icons.fastfood_rounded, 'fast food burger'),
    CatalogIcon('local_pizza', Icons.local_pizza_rounded, 'pizza'),
    CatalogIcon('bakery_dining', Icons.bakery_dining_rounded, 'boulangerie pain'),
    CatalogIcon('local_bar', Icons.local_bar_rounded, 'bar alcool sortie'),
    CatalogIcon('wine_bar', Icons.wine_bar_rounded, 'vin'),
    CatalogIcon('icecream', Icons.icecream_rounded, 'glace dessert'),
    CatalogIcon('lunch_dining', Icons.lunch_dining_rounded, 'déjeuner midi'),
    CatalogIcon('delivery_dining', Icons.delivery_dining_rounded, 'livraison'),
    CatalogIcon('kitchen', Icons.kitchen_rounded, 'cuisine'),
  ],
  'Loisirs': [
    CatalogIcon('sports_esports', Icons.sports_esports_rounded, 'jeux vidéo loisirs'),
    CatalogIcon('movie', Icons.movie_rounded, 'cinéma film'),
    CatalogIcon('music_note', Icons.music_note_rounded, 'musique concert'),
    CatalogIcon('theater_comedy', Icons.theater_comedy_rounded, 'théâtre spectacle'),
    CatalogIcon('menu_book', Icons.menu_book_rounded, 'livre lecture'),
    CatalogIcon('fitness_center', Icons.fitness_center_rounded, 'sport salle'),
    CatalogIcon('sports_soccer', Icons.sports_soccer_rounded, 'football sport'),
    CatalogIcon('pool', Icons.pool_rounded, 'piscine natation'),
    CatalogIcon('hiking', Icons.hiking_rounded, 'randonnée'),
    CatalogIcon('beach_access', Icons.beach_access_rounded, 'vacances plage'),
    CatalogIcon('luggage', Icons.luggage_rounded, 'voyage valise'),
    CatalogIcon('photo_camera', Icons.photo_camera_rounded, 'photo'),
    CatalogIcon('palette', Icons.palette_rounded, 'art dessin'),
    CatalogIcon('subscriptions', Icons.subscriptions_rounded, 'streaming abonnement'),
    CatalogIcon('pets', Icons.pets_rounded, 'animaux chien chat'),
  ],
  'Shopping': [
    CatalogIcon('shopping_bag', Icons.shopping_bag_rounded, 'achats shopping'),
    CatalogIcon('checkroom', Icons.checkroom_rounded, 'vêtements habits'),
    CatalogIcon('diamond', Icons.diamond_rounded, 'bijoux'),
    CatalogIcon('devices', Icons.devices_rounded, 'électronique high-tech'),
    CatalogIcon('computer', Icons.computer_rounded, 'ordinateur'),
    CatalogIcon('card_giftcard', Icons.card_giftcard_rounded, 'cadeau'),
    CatalogIcon('redeem', Icons.redeem_rounded, 'cadeau reçu'),
    CatalogIcon('spa', Icons.spa_rounded, 'beauté soin'),
    CatalogIcon('content_cut', Icons.content_cut_rounded, 'coiffeur'),
    CatalogIcon('toys', Icons.toys_rounded, 'jouets'),
  ],
  'Santé': [
    CatalogIcon('favorite', Icons.favorite_rounded, 'santé coeur'),
    CatalogIcon('local_hospital', Icons.local_hospital_rounded, 'hôpital'),
    CatalogIcon('medication', Icons.medication_rounded, 'médicaments pharmacie'),
    CatalogIcon('medical_services', Icons.medical_services_rounded, 'médecin'),
    CatalogIcon('vaccines', Icons.vaccines_rounded, 'vaccin'),
    CatalogIcon('visibility', Icons.visibility_rounded, 'lunettes opticien'),
    CatalogIcon('psychology', Icons.psychology_rounded, 'psy bien-être'),
    CatalogIcon('self_improvement', Icons.self_improvement_rounded, 'yoga méditation'),
  ],
  'Famille': [
    CatalogIcon('family_restroom', Icons.family_restroom_rounded, 'famille'),
    CatalogIcon('child_care', Icons.child_care_rounded, 'enfant bébé'),
    CatalogIcon('school', Icons.school_rounded, 'école éducation études'),
    CatalogIcon('volunteer_activism', Icons.volunteer_activism_rounded, 'don association'),
    CatalogIcon('elderly', Icons.elderly_rounded, 'parents âgés'),
    CatalogIcon('celebration', Icons.celebration_rounded, 'fête anniversaire'),
  ],
  'Argent': [
    CatalogIcon('payments', Icons.payments_rounded, 'salaire paie espèces'),
    CatalogIcon('account_balance', Icons.account_balance_rounded, 'banque'),
    CatalogIcon('account_balance_wallet', Icons.account_balance_wallet_rounded, 'portefeuille compte'),
    CatalogIcon('savings', Icons.savings_rounded, 'épargne tirelire intérêts'),
    CatalogIcon('credit_card', Icons.credit_card_rounded, 'carte bancaire'),
    CatalogIcon('attach_money', Icons.attach_money_rounded, 'argent dollar'),
    CatalogIcon('euro', Icons.euro_rounded, 'euro'),
    CatalogIcon('trending_up', Icons.trending_up_rounded, 'investissement bourse'),
    CatalogIcon('currency_exchange', Icons.currency_exchange_rounded, 'change devise'),
    CatalogIcon('request_quote', Icons.request_quote_rounded, 'impôts taxes'),
    CatalogIcon('security', Icons.security_rounded, 'assurance'),
    CatalogIcon('work', Icons.work_rounded, 'travail emploi'),
    CatalogIcon('storefront', Icons.storefront_rounded, 'vente boutique'),
    CatalogIcon('undo', Icons.undo_rounded, 'remboursement retour'),
    CatalogIcon('sell', Icons.sell_rounded, 'vente prix'),
  ],
  'Divers': [
    CatalogIcon('category', Icons.category_rounded, 'catégorie divers'),
    CatalogIcon('more_horiz', Icons.more_horiz_rounded, 'autre'),
    CatalogIcon('star', Icons.star_rounded, 'favori étoile'),
    CatalogIcon('build', Icons.build_rounded, 'outils'),
    CatalogIcon('local_post_office', Icons.local_post_office_rounded, 'poste courrier'),
    CatalogIcon('smoking_rooms', Icons.smoking_rooms_rounded, 'tabac'),
    CatalogIcon('church', Icons.church_rounded, 'culte'),
    CatalogIcon('gavel', Icons.gavel_rounded, 'justice avocat'),
    CatalogIcon('public', Icons.public_rounded, 'monde étranger'),
    CatalogIcon('wallet', Icons.wallet_rounded, 'portefeuille'),
  ],
};

final Map<String, CatalogIcon> iconByKey = {
  for (final g in iconGroups.values)
    for (final i in g) i.key: i,
};

IconData iconFor(String key) => iconByKey[key]?.icon ?? Icons.category_rounded;

/// Recherche (sans accents, insensible à la casse).
List<CatalogIcon> searchIcons(String q) {
  final n = _fold(q.trim());
  if (n.isEmpty) return iconByKey.values.toList();
  return iconByKey.values.where((i) => _fold('${i.key} ${i.words}').contains(n)).toList();
}

String _fold(String s) {
  const from = 'àâäéèêëîïôöùûüçœ';
  const to = 'aaaeeeeiioouuuco';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}
