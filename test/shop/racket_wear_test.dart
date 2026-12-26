import 'package:badminton/core/catalog.dart';
import 'package:badminton/core/character.dart';
import 'package:badminton/core/progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Progress progress;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    progress = Progress(await SharedPreferences.getInstance());
  });

  void play(int matches, {int coins = 0}) {
    for (var i = 0; i < matches; i++) {
      progress.recordMatch(coinsEarned: coins, rally: 1, smash: 1);
    }
  }

  test('a racket wears out after its matches and is repaired with coins', () {
    final racket = progress.racket;
    play(racket.matches - 1);
    expect(progress.isRacketWorn, isFalse);
    expect(progress.stats.power, 1);
    play(1);
    expect(progress.isRacketWorn, isTrue);
    expect(progress.stats.power, Racket.wornOut.power);
    expect(progress.fairStats.control, Racket.wornOut.control);

    expect(progress.repairRacket(racket), isFalse, reason: 'no coins');
    expect(progress.isRacketWorn, isTrue);
    progress.addCoins(racket.repairPrice + 7);
    expect(progress.repairRacket(racket), isTrue);
    expect(progress.coins, 7);
    expect(progress.matchesLeft(racket), racket.matches);
    expect(progress.stats.power, 1);
  });

  test('an early repair costs less, and a worn racket never gets worse', () {
    final racket = progress.racket;
    expect(progress.repairCost(racket), 0);
    play(1);
    expect(
      progress.repairCost(racket),
      inExclusiveRange(0, racket.repairPrice),
    );
    play(racket.matches * 3);
    expect(progress.matchesLeft(racket), 0);
    expect(progress.repairCost(racket), racket.repairPrice);
  });

  test('only the racket in use wears', () {
    final other = rackets[1];
    progress
      ..addCoins(other.price)
      ..chooseRacket(other);
    play(2);
    expect(progress.matchesLeft(other), other.matches - 2);
    expect(progress.matchesLeft(rackets.first), rackets.first.matches);
  });

  test('even a player who always loses can afford the repairs', () {
    for (final racket in rackets) {
      const lost = 10;
      const wonOnEasy = 40;
      final earned = racket.price == 0 ? lost : wonOnEasy;
      expect(racket.repairPrice, lessThan(racket.matches * earned));
    }
  });

  test('shoes are bought once, worn and make the player faster', () {
    final shoes = allShoes.last;
    expect(progress.chooseShoes(shoes), isFalse);
    progress.addCoins(shoes.price);
    expect(progress.chooseShoes(shoes), isTrue);
    expect(progress.coins, 0);
    expect(progress.look.shoes, shoes.color);
    expect(progress.stats.speed, shoes.stats.speed);
    expect(progress.fairStats.speed, 1);
    progress.chooseShoes(allShoes.first);
    expect(progress.chooseShoes(shoes), isTrue);
  });

  test('shoes reach the other phone, and older versions still work', () {
    final me = Character(
      id: 'custom-1',
      name: 'Me',
      gender: Gender.girl,
      look: AthleteLook(shoes: allShoes[2].color, racket: rackets[2].color),
    );
    expect(Character.tryDecode(me.encode())!.look, me.look);
    final old = me.encode().replaceAll(
      RegExp(r',"shoes":\d+,"racket":\d+'),
      '',
    );
    expect(old, isNot(contains('shoes')));
    expect(Character.tryDecode(old)!.look, const AthleteLook());
  });

  test('the shuttle colour is remembered, and white at first', () {
    expect(progress.shuttleColor, shuttleColors.first);
    for (final color in shuttleColors) {
      progress.setShuttleColor(color);
      expect(progress.shuttleColor, color);
    }
  });
}
