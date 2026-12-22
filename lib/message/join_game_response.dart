import '../state/app_controller.dart';
import 'executable_in_client.dart';

class JoinGameResponse implements ExecutableInClient {
  final String nickname;
  final bool isJoined;
  final int playersPerMatch;

  /// With special cards. A server from before them does not say, and only knows the classic mode.
  final bool isSpecial;

  JoinGameResponse.fromJson(Map<String, dynamic> json)
      : nickname = json['nickname'] as String,
        isJoined = json['isJoined'] as bool,
        playersPerMatch = json['playersPerMatch'] as int? ?? 2,
        isSpecial = json['mode'] == 'SPECIAL';

  @override
  void execute(AppController app) => app.match.handleJoinGameResponse(this);
}
