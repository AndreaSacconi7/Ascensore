import 'package:flutter/foundation.dart';

import '../app_screen_state.dart';
import '../auth/auth_service.dart';
import '../command/command.dart';
import '../config.dart';
import '../message/player_info_response.dart';
import '../model/special_card.dart';
import '../network/game_connection.dart';
import '../network/server_link.dart';
import 'match_controller.dart';
import 'message_inbox.dart';
import 'pace.dart';
import 'progress.dart';
import 'session_controller.dart';

/// Root of the client state. It wires together:
/// - the [session]: account, public nickname and connection to the server;
/// - the [match]: matchmaking, the table and the moves, online or offline;
/// - the inbox that applies server messages to them one at a time, in arrival order.
///
/// It also decides which [screen] is shown, from where the session and the match are.
class AppController extends ChangeNotifier {
  AppController({
    required AuthService auth,
    required GameConnector connector,
    Progress? progress,
    this.emailAccounts = emailAccountsEnabled,
    Duration trickDisplayTime = Pace.trick,
    Duration setResultDisplayTime = Pace.setResult,
    Duration specialDisplayTime = Pace.special,
    List<Duration>? reconnectBackoff,
    Duration heartbeatInterval = const Duration(seconds: 10),
  }) : progress = progress ?? Progress() {
    _inbox = MessageInbox(apply: (message) => message.execute(this));
    session = SessionController(
      auth: auth,
      connector: connector,
      emailAccounts: emailAccounts,
      onServerText: _onServerText,
      onLinkStateChanged: _onLinkStateChanged,
      onSignedOut: () {
        _pendingJoin = null;
        match.reset();
        this.progress.forget();
      },
      reconnectBackoff: reconnectBackoff,
      heartbeatInterval: heartbeatInterval,
    );
    match = MatchController(
      inbox: _inbox,
      sendToServer: session.send,
      nickname: () => session.nickname,
      trickDisplayTime: trickDisplayTime,
      setResultDisplayTime: setResultDisplayTime,
      specialDisplayTime: specialDisplayTime,
    );
    this.progress.connect(send: _sendIfReady, notify: match.showNotice);
    session.addListener(_updateScreen);
    match.addListener(_updateScreen);
  }

  late final SessionController session;
  late final MatchController match;
  late final MessageInbox _inbox;

  /// What the player has won, and their special cards, as the server says.
  final Progress progress;

  /// With email accounts the app opens on the login page; without, straight on the menu.
  final bool emailAccounts;

  // The match to join once the player is online (profile created, nickname chosen)
  ({int players, List<SpecialCard>? deck})? _pendingJoin;

  /// Getting the player online to join a match: shown as progress on the play button.
  bool get joining => _pendingJoin != null;

  late AppScreenState _screen = emailAccounts ? AppScreenState.login : AppScreenState.mainMenu;

  AppScreenState get screen => _screen;

  void _updateScreen() {
    final next = _screenNow();
    if (next != _screen) {
      _screen = next;
      notifyListeners();
    }
  }

  AppScreenState _screenNow() {
    if (session.phase == SessionPhase.replaced) return AppScreenState.sessionReplaced;
    switch (match.phase) {
      case MatchPhase.over:
        return AppScreenState.gameOver;
      case MatchPhase.waiting:
      case MatchPhase.playing:
        return AppScreenState.inGame;
      case MatchPhase.none:
        break;
    }
    return switch (session.phase) {
      SessionPhase.ready => AppScreenState.mainMenu,
      SessionPhase.choosingNickname => AppScreenState.chooseNickname,
      // Offline, with no profile or before going online: the menu is open to everyone
      SessionPhase.signedOut || SessionPhase.replaced => emailAccounts ? AppScreenState.login : AppScreenState.mainMenu,
    };
  }

  // ------------------------------------------------------------------
  // Player actions that need both the session and the match
  // ------------------------------------------------------------------

  /// Joins a match of [players] online, with a [deck] in the mode with special cards. A player who is not online yet
  /// first gets their profile (an anonymous one, the first time) and, if they have none, chooses a nickname; matchmaking
  /// follows by itself.
  Future<void> playOnline({int? players, List<SpecialCard>? deck}) async {
    if (session.phase == SessionPhase.ready) {
      match.joinGame(players: players, deck: deck);
      return;
    }
    _pendingJoin = (players: players ?? match.matchSize, deck: deck);
    notifyListeners();
    if (!await goOnline()) {
      _pendingJoin = null;
      notifyListeners();
    }
  }

  /// Gets the player online without joining a match, for what only the server knows. False if it cannot be done.
  Future<bool> goOnline() async {
    final online = await session.goOnline();
    if (!online) match.showNotice('Impossibile collegarsi al server, riprova tra poco.');
    return online;
  }

  /// Back to the menu from the nickname page, without joining.
  void cancelNickname() {
    _pendingJoin = null;
    session.cancelNickname();
    notifyListeners();
  }

  // While an offline match is in progress the server's messages about matches are ignored: its state is not ours now
  void _onServerText(String text) => _inbox.add(text, accountOnly: match.isOffline);

  bool _sendIfReady(Command command) {
    if (session.isOnline) session.send(command.toJson());
    return session.isOnline;
  }

  void _onLinkStateChanged(LinkState state) {
    if (state != LinkState.connected) progress.stopWaiting();
    if (state == LinkState.reconnecting && !match.isOffline) {
      // The server replays the full table state after reconnecting: queued updates are stale
      _inbox.clear();
    }
  }

  // ------------------------------------------------------------------
  // Messages that concern both the session and the match
  // ------------------------------------------------------------------

  void handlePlayerInfo(PlayerInfoResponse response) {
    if (match.isOffline) {
      if (!response.inMatch) {
        // The match on screen goes on. A refused token can wait until it is over: signing out would end it
        if (response.isLogged || response.needsNickname) session.handlePlayerInfo(response);
        return;
      }
      // An online match was waiting for the player to come back: there are other people in it
      match.reset();
    }
    session.handlePlayerInfo(response);
    if (response.isLogged) {
      match.handleLoggedIn(inMatch: response.inMatch);
      final join = _pendingJoin;
      if (join != null) {
        _pendingJoin = null;
        // Back in a match in progress (another device): that one comes first
        if (!response.inMatch) match.joinGame(players: join.players, deck: join.deck);
        notifyListeners();
      }
    }
  }

  void handleSessionReplaced() {
    final playingOffline = match.isOffline;
    if (!playingOffline) match.reset();
    session.handleSessionReplaced();
    // An offline match does not need the connection that the other device has taken
    if (playingOffline) session.leaveReplaced();
  }

  @override
  void dispose() {
    _inbox.clear();
    match.dispose();
    session.dispose();
    progress.dispose();
    super.dispose();
  }
}
