import '../state/app_controller.dart';

/// Payload of a server message; applies itself to the part of the client state it concerns.
abstract class ExecutableInClient {
  void execute(AppController app);
}

/// About the player's account, not the match: applied as it arrives, even while the match on screen is paused, or is
/// played offline.
abstract class AccountMessage implements ExecutableInClient {}

/// Reads a JSON object of nickname -> int, keeping the server's key order (it carries meaning).
Map<String, int> intMap(dynamic json) =>
    (json as Map<String, dynamic>? ?? const {}).map((key, value) => MapEntry(key, value as int));
