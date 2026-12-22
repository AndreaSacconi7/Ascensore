/// How hard a special card is to find: its price in the shop, and the coins a second copy turns into.
enum Rarity {
  common('Comune', price: 150, twinCoins: 40),
  rare('Rara', price: 300, twinCoins: 80),
  epic('Epica', price: 600, twinCoins: 150);

  final String label;
  final int price;
  final int twinCoins;

  const Rarity(this.label, {required this.price, required this.twinCoins});
}

/// The special cards. A player brings two to a match; after use, a card recharges over [load] floors (a hand is worth
/// one, two with an exact bet).
enum SpecialCard {
  doubleRide(
    'Doppia corsa',
    load: 6,
    rarity: Rarity.rare,
    when: 'prima di scommettere',
    text: 'I punti di questa mano valgono doppio, anche quelli persi.',
  ),
  swap(
    'Trasloco',
    load: 6,
    rarity: Rarity.epic,
    when: 'a inizio mano, prima delle scommesse',
    text: 'Scambi tutte le carte che hai in mano con un avversario.',
  ),
  afterYou(
    'Dopo di te',
    load: 5,
    rarity: Rarity.epic,
    when: 'appena vinci una presa',
    text: 'Cedi la presa a chi è arrivato secondo.',
  ),
  joker(
    'Jolly',
    load: 6,
    rarity: Rarity.epic,
    when: 'al tuo turno, prima di giocare',
    text: 'Una carta che hai in mano diventa del seme e del valore che vuoi.',
  ),
  brake(
    'Freno d\'emergenza',
    load: 5,
    rarity: Rarity.common,
    when: 'prima di scommettere',
    text: 'Se sbagli la scommessa non perdi punti.',
  ),
  peephole(
    'Spioncino',
    load: 3,
    rarity: Rarity.common,
    when: 'prima di scommettere',
    text: 'Guardi le carte di un avversario per 5 secondi.',
  ),
  floorChange(
    'Cambio piano',
    load: 5,
    rarity: Rarity.common,
    when: 'al tuo turno, durante la prima presa',
    text: 'Alzi o abbassi di 1 la tua scommessa.',
  ),
  outOfOrder(
    'Fuori servizio',
    load: 3,
    rarity: Rarity.common,
    when: 'prima di scommettere, con almeno 2 carte in mano',
    text: 'Vieti un numero a un avversario che deve ancora scommettere.',
  ),
  stairs(
    'Scala di servizio',
    load: 4,
    rarity: Rarity.rare,
    when: 'al tuo turno, quando devi rispondere al seme',
    text: 'Per questa presa puoi giocare qualsiasi carta.',
  ),
  newBriscola(
    'Cambio briscola',
    load: 4,
    rarity: Rarity.rare,
    when: 'a inizio mano, prima delle scommesse. Mai all\'ultimo piano',
    text: 'Si gira una nuova briscola.',
  );

  final String label;
  final int load;
  final Rarity rarity;

  /// When it may be used, to complete "Si usa …".
  final String when;
  final String text;

  const SpecialCard(
    this.label, {
    required this.load,
    required this.rarity,
    required this.when,
    required this.text,
  });
}

/// The cards with these names; one this version does not know is skipped.
List<SpecialCard> specialCardsNamed(dynamic names) => List.unmodifiable([
      for (final name in names as List)
        if (SpecialCard.values.asNameMap()[name] case final card?) card,
    ]);

/// One of the cards a player brought to the match, and the floors it still needs to recharge.
class HeldSpecial {
  final SpecialCard card;
  final int wait;

  /// What [wait] was before the hand that just ended, to show how far the card has recharged.
  final int waitBefore;

  const HeldSpecial(this.card, {this.wait = 0, this.waitBefore = 0});

  bool get isCharged => wait == 0;

  /// Share of the recharge already done, from 0 to 1.
  double get charge => 1 - wait / card.load;

  HeldSpecial withWait(int next) => HeldSpecial(card, wait: next, waitBefore: wait);

  /// The hand is over: one floor closer, two after an exact bet. The top floor gives every card back.
  HeldSpecial recharged({required bool exactBet, required bool toTop}) =>
      withWait(toTop ? 0 : (wait - (exactBet ? 2 : 1)).clamp(0, card.load));
}
