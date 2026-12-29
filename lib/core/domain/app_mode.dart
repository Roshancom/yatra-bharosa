/// Active persona of the app user.
///
/// Shared kernel: the theme, the navigation shell and several features depend
/// on it, so it lives in `core/domain` instead of a single feature.
enum AppMode {
  /// Traveller sharing a journey.
  yatri,

  /// Guardian following travellers.
  abhibhavak,
}
