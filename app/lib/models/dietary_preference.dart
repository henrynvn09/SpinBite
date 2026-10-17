enum DietaryPreference {
  halal('HALAL', 'Halal'),
  vegetarian('VEGETARIAN', 'Vegetarian'),
  vegan('VEGAN', 'Vegan');

  final String key;
  final String label;

  const DietaryPreference(this.key, this.label);

  static DietaryPreference? fromKey(String key) {
    for (final pref in DietaryPreference.values) {
      if (pref.key.toUpperCase() == key.toUpperCase()) {
        return pref;
      }
    }
    return null;
  }
}
