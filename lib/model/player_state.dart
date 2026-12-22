enum PlayerState {
  // In a match that has not started yet
  IDLE,
  // Someone else's turn
  WAIT,
  // May use a special card before anyone bets, or pass
  SPECIAL,
  // Must bet
  BET,
  // Must play a card
  PUT,
  // Has just taken a trick and may give it away with a special card, or pass
  GIVE,
  // Left the match
  EXIT,
}
