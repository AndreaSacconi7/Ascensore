import '../model/special_card.dart';
import '../state/app_controller.dart';
import 'executable_in_client.dart';

/// The match is played with special cards: yours, and how many each player brought and has charged.
class SpecialCardsUpdate implements ExecutableInClient {
  final Map<SpecialCard, int> waits;
  final Map<String, int> charged;
  final Map<String, int> counts;

  SpecialCardsUpdate.fromJson(Map<String, dynamic> json)
      : waits = {
          for (final held in (json['cards'] as List).cast<Map<String, dynamic>>())
            SpecialCard.values.byName(held['card'] as String): held['wait'] as int,
        },
        charged = intMap(json['charged']),
        counts = intMap(json['counts']);

  @override
  void execute(AppController app) => app.match.handleSpecialCardsUpdate(this);
}
