/// What makes one player or racket different from another. 1 is average.
class AthleteStats {
  const AthleteStats({this.speed = 1, this.power = 1, this.control = 1});

  final double speed;
  final double power;
  final double control;

  AthleteStats operator *(AthleteStats other) => AthleteStats(
    speed: speed * other.speed,
    power: power * other.power,
    control: control * other.control,
  );
}
