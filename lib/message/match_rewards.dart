import '../model/load.dart';
import '../state/app_controller.dart';
import 'executable_in_client.dart';

/// What the online match that just ended brought.
class MatchRewards implements ExecutableInClient {
  /// May be negative.
  final int trophies;

  /// The ones for the exact bets included.
  final int coins;

  /// For the winner; null with no room left for it ([liftFull]), and more coins instead.
  final LoadKind? load;
  final bool liftFull;

  MatchRewards.fromJson(Map<String, dynamic> json)
      : trophies = json['trophies'] as int,
        coins = json['coins'] as int,
        load = LoadKind.values.asNameMap()[json['load']],
        liftFull = json['liftFull'] as bool? ?? false;

  @override
  void execute(AppController app) => app.match.handleMatchRewards(this);
}
