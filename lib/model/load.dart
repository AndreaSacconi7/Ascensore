import 'special_card.dart';

/// What the goods lift carries, from the smallest to the richest. It climbs one floor an hour.
///
/// Prices, times and chances are here only to be shown: the server applies its own, the same ones.
enum LoadKind {
  parcel('Pacco', hours: 3, cards: 1, price: 100, common: 70, rare: 25, epic: 5),
  suitcase('Valigia', hours: 6, cards: 1, price: 250, common: 45, rare: 40, epic: 15),
  chest('Baule', hours: 10, cards: 2, price: 500, common: 20, rare: 50, epic: 30);

  final String label;
  final int hours;
  final int cards;
  final int price;

  // Chances in a hundred that a card inside is of each rarity
  final int common;
  final int rare;
  final int epic;

  const LoadKind(
    this.label, {
    required this.hours,
    required this.cards,
    required this.price,
    required this.common,
    required this.rare,
    required this.epic,
  });

  int oddsOf(Rarity rarity) => switch (rarity) { Rarity.common => common, Rarity.rare => rare, Rarity.epic => epic };
}

/// A load the player owns: waiting on the ground floor, or on its way up until [arrivesAt].
class Load {
  /// The server's name for it.
  final int id;
  final LoadKind kind;
  final DateTime? arrivesAt;

  const Load(this.id, this.kind, {this.arrivesAt});

  bool get onLift => arrivesAt != null;

  /// How far it has climbed at [now]: 0 on the ground floor, 1 at the top.
  double climbAt(DateTime now) {
    final arrival = arrivesAt;
    if (arrival == null) return 0;
    return (1 - arrival.difference(now).inMilliseconds / Duration(hours: kind.hours).inMilliseconds).clamp(0.0, 1.0);
  }

  Duration timeLeftAt(DateTime now) => Duration(hours: kind.hours) * (1 - climbAt(now));
}

/// A card the player got. One they already had turns into [twinCoins] instead.
typedef GainedCard = ({SpecialCard card, int twinCoins});

/// What the player got from a load, a floor of the building or the shop.
typedef Gained = ({List<GainedCard> cards, int coins, LoadKind? load});

/// A floor of the building: the trophies that take a player there, and the gift waiting on it.
class PalaceFloor {
  final int trophies;
  final int coins;
  final LoadKind? load;
  final SpecialCard? card;

  const PalaceFloor(this.trophies, {this.coins = 0, this.load, this.card});
}

const palaceFloors = [
  PalaceFloor(0),
  PalaceFloor(30, coins: 100),
  PalaceFloor(70, load: LoadKind.parcel),
  PalaceFloor(120, card: SpecialCard.floorChange),
  PalaceFloor(180, coins: 200),
  PalaceFloor(250, load: LoadKind.suitcase),
  PalaceFloor(330, card: SpecialCard.stairs),
  PalaceFloor(420, coins: 400),
  PalaceFloor(520, load: LoadKind.chest),
  PalaceFloor(650, card: SpecialCard.afterYou),
];
