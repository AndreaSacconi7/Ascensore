import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../model/seed.dart';

/// What the player chose on this device: their mascot, and whether the game makes sounds.
class Settings extends ChangeNotifier {
  static const _mascotKey = 'mascot';
  static const _soundKey = 'sound';

  SharedPreferences? _store;
  Seed _mascot = Seed.COINS;
  bool _sound = true;

  Seed get mascot => _mascot;
  bool get sound => _sound;

  /// Reads the saved choices. Without storage (a private browser window) they last until the app is closed.
  Future<void> load() async {
    try {
      final store = _store = await SharedPreferences.getInstance();
      _mascot = Seed.values.asNameMap()[store.getString(_mascotKey)] ?? _mascot;
      _sound = store.getBool(_soundKey) ?? _sound;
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
}
