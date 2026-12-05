import 'package:flutter/material.dart';

/// Shared category icon keys + color parsing for list headers and CRUD.
class CategoryStyle {
  CategoryStyle._();

  /// Curated grid for category picker (clean, not 40+ chips).
  static const List<String> featuredIconKeys = [
    'eco',
    'grocery',
    'dairy',
    'clean',
    'meat',
    'bakery',
    'drinks',
    'frozen',
    'fruit',
    'fish',
    'snack',
    'pets',
    'home',
    'health',
    'baby',
    'category',
  ];

  static const Map<String, IconData> icons = {
    'eco': Icons.eco_outlined,
    'grocery': Icons.shopping_basket_outlined,
    'cart': Icons.shopping_cart_outlined,
    'dairy': Icons.water_drop_outlined,
    'milk': Icons.local_cafe_outlined,
    'clean': Icons.cleaning_services_outlined,
    'soap': Icons.soap_outlined,
    'meat': Icons.set_meal_outlined,
    'restaurant': Icons.restaurant_outlined,
    'bakery': Icons.bakery_dining_outlined,
    'cake': Icons.cake_outlined,
    'drinks': Icons.local_drink_outlined,
    'wine': Icons.wine_bar_outlined,
    'coffee': Icons.coffee_outlined,
    'frozen': Icons.ac_unit_outlined,
    'ice': Icons.icecream_outlined,
    'pets': Icons.pets_outlined,
    'home': Icons.home_outlined,
    'kitchen': Icons.kitchen_outlined,
    'fridge': Icons.kitchen,
    'fruit': Icons.apple,
    'veggie': Icons.grass_outlined,
    'fish': Icons.set_meal,
    'egg': Icons.egg_outlined,
    'bread': Icons.breakfast_dining_outlined,
    'pizza': Icons.local_pizza_outlined,
    'fastfood': Icons.fastfood_outlined,
    'snack': Icons.cookie_outlined,
    'candy': Icons.cake,
    'health': Icons.health_and_safety_outlined,
    'pharmacy': Icons.local_pharmacy_outlined,
    'baby': Icons.child_care_outlined,
    'clothes': Icons.checkroom_outlined,
    'tools': Icons.build_outlined,
    'electronics': Icons.devices_outlined,
    'office': Icons.work_outline,
    'garden': Icons.yard_outlined,
    'car': Icons.directions_car_outlined,
    'sport': Icons.fitness_center_outlined,
    'beauty': Icons.spa_outlined,
    'book': Icons.menu_book_outlined,
    'gift': Icons.card_giftcard_outlined,
    'star': Icons.star_outline,
    'heart': Icons.favorite_outline,
    'tag': Icons.local_offer_outlined,
    'box': Icons.inventory_2_outlined,
    'category': Icons.category_outlined,
  };

  static IconData iconFor(String? key) {
    if (key == null || key.isEmpty) return Icons.category_outlined;
    return icons[key] ?? Icons.category_outlined;
  }

  /// Best-effort icon key from a category title (import / SoftList headers).
  static String guessIcon(String name) {
    final t = name.toLowerCase();
    bool has(String a) => t.contains(a);
    if (has('limp') ||
        has('deterg') ||
        has('lavaplat') ||
        has('desinf') ||
        has('cloro') ||
        has('jabón') ||
        has('jabon') ||
        has('suavizan') ||
        has('desengrasa') ||
        has('esponja') ||
        has('guante')) {
      return 'clean';
    }
    if (has('papel') ||
        has('servillet') ||
        has('toall') ||
        has('aluminio') ||
        has('ziploc') ||
        has('bolsa')) {
      return 'home';
    }
    if (has('láct') ||
        has('lact') ||
        has('leche') ||
        has('yogurt') ||
        has('queso') ||
        has('mantequill')) {
      return 'dairy';
    }
    if (has('carne') ||
        has('pollo') ||
        has('res') ||
        has('cerdo') ||
        has('embutid')) {
      return 'meat';
    }
    if (has('fruta') ||
        has('verdura') ||
        has('hortal') ||
        has('vegetal') ||
        has('huevo')) {
      return 'fruit';
    }
    if (has('pesc') || has('marisc') || has('atún') || has('atun')) {
      return 'fish';
    }
    if (has('pan') || has('panader') || has('galleta') || has('harina')) {
      return 'bakery';
    }
    if (has('bebida') ||
        has('jugo') ||
        has('refresco') ||
        has('agua') ||
        has('café') ||
        has('cafe') ||
        has('vino') ||
        has('cerveza')) {
      return 'drinks';
    }
    if (has('congel') || has('hielo')) return 'frozen';
    if (has('snack') || has('dulce') || has('chiche') || has('golos')) {
      return 'snack';
    }
    if (has('bebé') || has('bebe') || has('pañal') || has('panal')) {
      return 'baby';
    }
    if (has('mascot') || has('perro') || has('gato')) return 'pets';
    if (has('farmac') || has('salud') || has('medic')) return 'health';
    if (has('belleza') || has('cuidado') || has('higiene personal')) {
      return 'beauty';
    }
    if (has('comestib') || has('abarro') || has('despensa') || has('granos')) {
      return 'grocery';
    }
    if (has('eco') || has('orgán') || has('organ')) return 'eco';
    return 'category';
  }

  /// Matching accent color for [guessIcon].
  static String guessColor(String name) {
    switch (guessIcon(name)) {
      case 'clean':
        return '#6A1B9A';
      case 'home':
        return '#455A64';
      case 'dairy':
        return '#1565C0';
      case 'meat':
        return '#C62828';
      case 'fruit':
        return '#2E7D32';
      case 'fish':
        return '#0277BD';
      case 'bakery':
        return '#EF6C00';
      case 'drinks':
        return '#00838F';
      case 'frozen':
        return '#0277BD';
      case 'snack':
        return '#F9A825';
      case 'baby':
        return '#AD1457';
      case 'pets':
        return '#5D4037';
      case 'health':
        return '#00695C';
      case 'beauty':
        return '#AD1457';
      case 'grocery':
        return '#F9A825';
      case 'eco':
        return '#2E7D32';
      default:
        return '#455A64';
    }
  }

  static Color? parseColor(String? hex) {
    if (hex == null || hex.isEmpty) return null;
    var v = hex.replaceAll('#', '').trim();
    if (v.length == 3) {
      v = '${v[0]}${v[0]}${v[1]}${v[1]}${v[2]}${v[2]}';
    }
    if (v.length == 6) v = 'FF$v';
    if (v.length != 8) return null;
    final n = int.tryParse(v, radix: 16);
    return n == null ? null : Color(n);
  }

  /// Normalize to `#RRGGBB` or null if invalid.
  static String? normalizeHex(String? input) {
    final c = parseColor(input);
    if (c == null) return null;
    final rgb = c.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static String hexFromColor(Color c) {
    final rgb = c.toARGB32() & 0xFFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static const List<String> presetColors = [
    '#2E7D32',
    '#43A047',
    '#F9A825',
    '#FF8F00',
    '#EF6C00',
    '#C62828',
    '#AD1457',
    '#6A1B9A',
    '#4527A0',
    '#1565C0',
    '#0277BD',
    '#00838F',
    '#00695C',
    '#558B2F',
    '#5D4037',
    '#455A64',
    '#212121',
    '#F4511E',
  ];
}
