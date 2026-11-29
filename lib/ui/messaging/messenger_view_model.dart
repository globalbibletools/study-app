import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:gbt/ui/messaging/ephemeral_message.dart';
import 'package:gbt/ui/messaging/raw_text_message.dart';
import 'package:gbt/ui/messaging/user_message.dart';

class MessengerViewModel extends ChangeNotifier {
  Timer? _timer;
  int _nextId = 0;

  EphemeralMessage? _visible;
  EphemeralMessage? get visibleMessage => _visible;

  final List<EphemeralMessage> _pending = [];
  UnmodifiableListView<EphemeralMessage> get pendingMessages =>
      UnmodifiableListView(_pending);
  bool get hasPendingMessages => _pending.isNotEmpty;

  String showInfo(String text) =>
      _show(MessageSeverity.info, RawTextMessage(text));
  String showSuccess(String text) =>
      _show(MessageSeverity.success, RawTextMessage(text));
  String showWarning(String text) =>
      _show(MessageSeverity.warning, RawTextMessage(text));
  String showError(String text) =>
      _show(MessageSeverity.error, RawTextMessage(text));

  String showInfoMessage(UserMessage message) =>
      _show(MessageSeverity.info, message);
  String showSuccessMessage(UserMessage message) =>
      _show(MessageSeverity.success, message);
  String showWarningMessage(UserMessage message) =>
      _show(MessageSeverity.warning, message);
  String showErrorMessage(UserMessage message) =>
      _show(MessageSeverity.error, message);

  String _show(MessageSeverity severity, UserMessage message) {
    final visibleId = _refreshVisibleDuplicate(severity, message.semanticId);
    if (visibleId != null) return visibleId;

    final queuedDuplicate = _findQueuedDuplicate(severity, message.semanticId);
    if (queuedDuplicate != null) return queuedDuplicate.id;

    final ephemeralMessage = EphemeralMessage(
      id: 'message-${++_nextId}',
      severity: severity,
      message: message,
    );

    if (_visible == null) {
      _visible = ephemeralMessage;
      _startTimer();
      notifyListeners();
    } else {
      _pending.add(ephemeralMessage);
    }

    return ephemeralMessage.id;
  }

  String? _refreshVisibleDuplicate(
    MessageSeverity severity,
    String semanticId,
  ) {
    final visible = _visible;
    if (visible == null || !visible.matches(severity, semanticId)) return null;

    _startTimer();
    return visible.id;
  }

  EphemeralMessage? _findQueuedDuplicate(
    MessageSeverity severity,
    String semanticId,
  ) {
    for (final message in _pending) {
      if (message.matches(severity, semanticId)) return message;
    }
    return null;
  }

  void dismissVisible() {
    if (_visible == null) return;

    _timer?.cancel();
    _timer = null;
    _visible = null;

    if (_pending.isNotEmpty) {
      _visible = _takeNext();
      _startTimer();
    }

    notifyListeners();
  }

  EphemeralMessage _takeNext() {
    var bestIndex = 0;
    for (var i = 1; i < _pending.length; i++) {
      if (_pending[i].severity.priority >
          _pending[bestIndex].severity.priority) {
        bestIndex = i;
      }
    }
    return _pending.removeAt(bestIndex);
  }

  void _startTimer() {
    _timer?.cancel();
    final message = _visible;
    if (message == null) {
      _timer = null;
      return;
    }
    _timer = Timer(message.severity.visibilityTimeout, dismissVisible);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    _pending.clear();
    _visible = null;
    super.dispose();
  }
}
