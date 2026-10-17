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
