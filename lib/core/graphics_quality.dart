/// How good the game should look, chosen by the player to suit their phone.
enum GraphicsQuality {
  auto('Auto', 'Picks what suits this phone'),
  low('Low', 'Fastest, for older phones and to save battery'),
  medium('Medium', 'Soft shadows and light scenery'),
  high('High', 'Real shadows and full scenery'),
  ultra('Ultra', 'Everything, for the newest phones');

  const GraphicsQuality(this.label, this.hint);
  final String label;
  final String hint;

  /// What to draw, where [suited] is what [auto] found best for this phone.
  GraphicsProfile profile({required GraphicsProfile suited}) => switch (this) {
    auto => suited,
    low => GraphicsProfile.low,
    medium => GraphicsProfile.medium,
    high => GraphicsProfile.high,
    ultra => GraphicsProfile.ultra,
  };
}

/// What a level of quality costs and shows.
enum GraphicsProfile {
  low(
    pixelRatio: 1.5,
    lowestScale: 0.7,
    nature: 0.2,
    leaves: 0,
    groundStep: 2.4,
    watchers: 0,
  ),
  medium(
    pixelRatio: 1.75,
    lowestScale: 0.75,
    nature: 0.4,
    leaves: 0.3,
    groundStep: 1.6,
  ),
  high(
    pixelRatio: 2,
    lowestScale: 0.55,
    nature: 1,
    leaves: 1,
    groundStep: 0.8,
    shadowSize: 1024,
  ),
  ultra(
    pixelRatio: 2.5,
    lowestScale: 0.7,
    nature: 1.8,
    leaves: 1.7,
    groundStep: 0.6,
    shadowSize: 2048,
    hasGlow: true,
  );

  const GraphicsProfile({
    required this.pixelRatio,
    required this.lowestScale,
    required this.nature,
    required this.leaves,
    required this.groundStep,
    this.watchers = 2,
    this.shadowSize = 0,
    this.hasGlow = false,
  });

  /// The next one down, or null when nothing is cheaper.
  GraphicsProfile? get cheaper => index == 0 ? null : values[index - 1];

  String get label => GraphicsQuality.values.byName(name).label;

  /// The most pixels to draw for each point of the screen, in one direction.
  final double pixelRatio;

  /// How far the picture may shrink when the phone can't keep up.
  final double lowestScale;

  /// How much grass, flowers and bushes there are, where 1 is normal.
  final double nature;

  /// How many single leaves a tree has, where 1 is normal.
  final double leaves;

  /// Metres between the points that give the ground its shades.
  final double groundStep;

  /// People beside the court.
  final int watchers;

  /// Pixels along the side of the shadow picture, or 0 for soft patches.
  final int shadowSize;

  /// Bright spots shine a little, and corners are darker.
  final bool hasGlow;

  bool get hasRealShadows => shadowSize > 0;

  /// Thin lines break into dashes where there are few pixels to draw them.
  bool get hasThickLines => !hasRealShadows;
}
