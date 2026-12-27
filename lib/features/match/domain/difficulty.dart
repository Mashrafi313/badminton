/// How well the computer plays.
enum Difficulty {
  easy('Easy', 0.05),
  medium('Medium', 0.4),
  hard('Hard', 0.68),
  pro('Pro', 0.92);

  const Difficulty(this.label, this.skill);
  final String label;
  final double skill;
}
