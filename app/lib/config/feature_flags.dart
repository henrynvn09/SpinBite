enum CuisineMode {
  hardcoded,
  database,
  disabled,
}

class FeatureFlags {
  // Boolean feature toggles
  static const bool enableRankedListView = true;
  static const bool enableVetoAction = true;
  static const bool enableDietarySettings = true;
  static const bool enableLocalHistory = true;

  // 3-state cuisine mode
  static const CuisineMode cuisineMode = CuisineMode.database;
}

