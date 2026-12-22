import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../message/executable_in_client.dart';
import '../message/server_message.dart';

/// Applies server messages one at a time, in arrival order.
///
/// After a trick or a set the match pauses the inbox for a while so players can see the cards before
/// the table is cleared; messages that arrive meanwhile wait their turn instead of being applied out of
/// order. Only what concerns the player's account does not wait.
class MessageInbox {
  MessageInbox({required this.apply});

  /// Applies one message to the client state.
  final void Function(ExecutableInClient message) apply;

  final Queue<ExecutableInClient> _queue = Queue();
  Timer? _pause;
  VoidCallback? _onResume;

  bool get isPaused => _pause != null;

  /// Decodes a message (as JSON text) and applies it, or queues it behind a pause. With [accountOnly], what the
  /// server says about a match is dropped: the one on screen is offline.
  void add(String raw, {bool accountOnly = false}) {
    final ExecutableInClient? message;
    try {
      message = decodeServerMessage(raw);
    } catch (e) {
      debugPrint('Unreadable server message: $e');
      return;
    }
    if (message == null) {
      debugPrint('Unknown server message: $raw');
      return;
    }
    if (message is AccountMessage) {
      _apply(message);
      return;
    }
    if (accountOnly) return;
    _queue.add(message);
    _drain();
  }

  /// Holds the queue for [time], then runs [onResume] and applies what arrived meanwhile.
  void pause(Duration time, VoidCallback onResume) {
    _onResume = onResume;
    _pause = Timer(time, resume);
  }

  /// Ends the pause in progress, if any.
  void resume() {
    final onResume = _onResume;
    _pause?.cancel();
    _pause = null;
    _onResume = null;
    onResume?.call();
    _drain();
  }

  /// Drops queued messages and any pause in progress.
  void clear() {
    _pause?.cancel();
    _pause = null;
    _onResume = null;
    _queue.clear();
  }

  void _drain() {
    while (!isPaused && _queue.isNotEmpty) {
      _apply(_queue.removeFirst());
    }
  }

  void _apply(ExecutableInClient message) {
    try {
      apply(message);
    } catch (e, stack) {
      debugPrint('Failed to apply ${message.runtimeType}: $e\n$stack');
    }
  }
}
