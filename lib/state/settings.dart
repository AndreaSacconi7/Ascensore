import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/seed.dart';

/// What the player chose on this device: their mascot, whether the game makes sounds, and the kind of match they play.
class Settings extends ChangeNotifier {
  static const _mascotKey = 'mascot';
  static const _soundKey = 'sound';
  static const _onlineKey = 'online';
  static const _playersKey = 'players';
  static const _specialCardsKey = 'specialCards';

  SharedPreferences? _store;
  Seed _mascot = Seed.COINS;
  bool _sound = true;
  // Offline and without special cards at first: someone opening the link can play at once, and learns the rules first
  bool _online = false;
  int _players = 2;
  bool _specialCards = false;

  Seed get mascot => _mascot;
  bool get sound => _sound;
  bool get online => _online;

  /// Players at the table, you included, online and offline.
  int get players => _players;

  /// The mode with the special cards, online and offline.
  bool get specialCards => _specialCards;

  /// Reads the saved choices. Without storage (a private browser window) they last until the app is closed.
  Future<void> load() async {
    try {
      final store = _store = await SharedPreferences.getInstance();
      _mascot = Seed.values.asNameMap()[store.getString(_mascotKey)] ?? _mascot;
      _sound = store.getBool(_soundKey) ?? _sound;
      _online = store.getBool(_onlineKey) ?? _online;
      _players = (store.getInt(_playersKey) ?? _players).clamp(2, 4);
      _specialCards = store.getBool(_specialCardsKey) ?? _specialCards;
      notifyListeners();
    } catch (e) {
      debugPrint('Settings not available: $e');
    }
  }

  set mascot(Seed value) {
    _mascot = value;
    _store?.setString(_mascotKey, value.name).ignore();
    notifyListeners();
  }

  set sound(bool value) {
    _sound = value;
    _store?.setBool(_soundKey, value).ignore();
    notifyListeners();
  }

  set online(bool value) {
    _online = value;
    _store?.setBool(_onlineKey, value).ignore();
    notifyListeners();
  }

  set players(int value) {
    _players = value;
    _store?.setInt(_playersKey, value).ignore();
    notifyListeners();
  }

  set specialCards(bool value) {
    _specialCards = value;
    _store?.setBool(_specialCardsKey, value).ignore();
    notifyListeners();
  }
}
