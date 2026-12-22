/// How long things stay on screen during a match. The offline match waits for them too, so that its bots do not play
/// while the player is still looking at something else.
class Pace {
  Pace._();

  /// A finished trick on the table.
  static const trick = Duration(seconds: 2);

  /// A trick that a special card has just given to someone else.
  static const trickGiven = Duration(milliseconds: 1100);

  /// A special card in the middle of the screen, as someone uses it.
  static const special = Duration(milliseconds: 1400);

  /// An opponent's hand seen through the peephole.
  static const shownHand = Duration(seconds: 5);

  /// The time to use a special card before the bets, then on a trick just taken: longer if it was one too many.
  static const beforeBets = Duration(seconds: 5);
  static Duration giveTrick({required bool tooMany}) => Duration(milliseconds: tooMany ? 4000 : 1400);

  /// The end of a hand, from its last card: that trick, then the results on the closed doors. The player can cut
  /// them short.
  static const setResult = Duration(seconds: 7);

  /// The last trick of a hand, before the doors close on it.
  static const lastTrick = Duration(milliseconds: 1300);

  /// The ride to the next floor behind closed doors. The top floor has a rule to read.
  static Duration ride({required bool toTop}) => Duration(milliseconds: toTop ? 2700 : 1700);
}
