/// One background image per screen. TIMELINE has one slot per year, and only 2025-2027 have images.
/// To add a slot, add one line here. Keep [id] stable: it names the saved custom image.
enum AppBackgroundSlot {
  home(
    'home_screen',
    'Home screen',
    'assets/images/backgrounds/home_screen.webp',
  ),
  colorTable(
    'color_table',
    'COLOR TABLE',
    'assets/images/backgrounds/color_table.webp',
  ),
  drawing('drawing', 'DRAWING', 'assets/images/backgrounds/drawing.webp'),
  logoLamp(
    'logo_lamp',
    'LOGO / LAMP',
    'assets/images/backgrounds/logo_lamp.webp',
  ),
  timeline2025(
    'timeline_2025',
    'TIMELINE 2025',
    'assets/images/backgrounds/timeline_2025.webp',
  ),
  timeline2026(
    'timeline_2026',
    'TIMELINE 2026',
    'assets/images/backgrounds/timeline_2026.webp',
  ),
  timeline2027(
    'timeline_2027',
    'TIMELINE 2027',
    'assets/images/backgrounds/timeline_2027.webp',
  ),
  qcChecksheet(
    'qc_checksheet',
    'QC Checksheet',
    'assets/images/backgrounds/qc_checksheet.webp',
  );

  const AppBackgroundSlot(this.id, this.displayName, this.defaultAsset);

  /// Storage key for the custom image.
  final String id;
  final String displayName;
  final String defaultAsset;

  /// The TIMELINE slot for [year], or null when that year has no image (the neutral background is used).
  static AppBackgroundSlot? timelineForYear(int? year) => switch (year) {
    2025 => timeline2025,
    2026 => timeline2026,
    2027 => timeline2027,
    _ => null,
  };
}
