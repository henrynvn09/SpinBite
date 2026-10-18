enum SpinMode {
  cuisine('cuisine', '🍜 Cuisine'),
  dish('dish', '🍲 Dish'),
  restaurant('restaurant', '🏪 Restaurant');

  final String value;
  final String label;

  const SpinMode(this.value, this.label);

  static SpinMode fromString(String? raw) {
    switch (raw?.toLowerCase()) {
      case 'cuisine':
        return SpinMode.cuisine;
      case 'dish':
        return SpinMode.dish;
      case 'restaurant':
      default:
        return SpinMode.restaurant;
    }
  }
}

const Map<String, String> defaultCuisineEmojis = {
  'vietnamese': '🍜',
  'mexican': '🌮',
  'italian': '🍕',
  'japanese': '🍣',
  'thai': '🍲',
  'american': '🍔',
  'bbq': '🍖',
  'indian': '🍛',
  'korean': '🥘',
  'mediterranean': '🧆',
  'chinese': '🥡',
  'greek': '🥗',
  'french': '🥐',
};

String getCuisineEmoji(String cuisine) {
  final lower = cuisine.toLowerCase();
  for (final entry in defaultCuisineEmojis.entries) {
    if (lower.contains(entry.key)) {
      return entry.value;
    }
  }
  return '🍽️';
}
