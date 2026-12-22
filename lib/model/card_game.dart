import 'package:ascensore_client/model/seed.dart';

/// A card of the 40-card Italian deck: value 1 is the ace, 8-10 are jack, knight and king.
class CardGame {
  final Seed seed;
  final int value;

  /// Made by a joker: not the card of the deck, which may be on the table too.
  final bool wild;

  const CardGame(this.seed, this.value, {this.wild = false});

  CardGame.fromJson(Map<String, dynamic> json)
      : seed = Seed.values.byName(json['seed'] as String),
        value = json['value'] as int,
        wild = json['wild'] as bool? ?? false;

  Map<String, dynamic> toJson() => {'seed': seed.name, 'value': value, if (wild) 'wild': true};

  /// Asset for this card, e.g. "assets/cards/SWORDS_4.png".
  String get imagePath => 'assets/cards/${seed.name}_$value.png';

  @override
  bool operator ==(Object other) =>
      other is CardGame && other.seed == seed && other.value == value && other.wild == wild;

  @override
  int get hashCode => Object.hash(seed, value, wild);

  @override
  String toString() => '${seed.name}_$value${wild ? '*' : ''}';
}
