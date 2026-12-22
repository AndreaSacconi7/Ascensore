import '../state/app_controller.dart';
import 'executable_in_client.dart';

/// The players with the most trophies, best first, and the place of this one.
class Leaderboard extends AccountMessage {
  /// Players with as many trophies share the place.
  final List<({int place, String nickname, int trophies})> players;

  final int place;
  final int trophies;

  Leaderboard.fromJson(Map<String, dynamic> json)
      : players = [
          for (final row in (json['players'] as List).cast<Map<String, dynamic>>())
            (place: row['place'] as int, nickname: row['nickname'] as String, trophies: row['trophies'] as int),
        ],
        place = json['place'] as int,
        trophies = json['trophies'] as int;

  @override
  void execute(AppController app) => app.progress.handleLeaderboard(this);
}
