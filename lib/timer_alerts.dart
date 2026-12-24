import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';

class TimerAlerts {
  TimerAlerts(this._prefs);

  static const _channel = MethodChannel('focusdeck/timer');
  static const _asked = 'focusdeck.timer.permissionAsked';
  final SharedPreferences _prefs;
  Future<void>? _request;
  int _revision = 0;

  Future<void> _invoke(String method, [Object? arguments]) async {
    try {
      await _channel.invokeMethod<void>(method, arguments);
    } on PlatformException {
      // Timer state and foreground feedback are independent of permission.
    } on MissingPluginException {
      // The timer also runs on hosts without a notification implementation.
    }
  }

  Future<void> _askOnce() async {
    if (_prefs.getBool(_asked) == true) return;
    await _invoke('requestPermission');
    try {
      await _prefs.setBool(_asked, true);
    } on Exception {
      // A storage failure must not prevent scheduling the first timer.
    }
  }

  void sync(Session? run, String language, {bool started = false}) {
    if (started) _request ??= _askOnce();
    final revision = ++_revision;
    final end = run?.deadlineMs;
    if (end == null) {
      unawaited(_invoke('cancel'));
      return;
    }

    // Schedule both ends now. The process can sleep through the entire break.
    final focus = run!.stage == Stage.focus;
    final zh = language == 'zh';
    final deadlines = {
      if (focus) 'focus': end,
      'rest': focus ? end + Session.breakMs : end,
      'focusMessage': zh
          ? '专注结束，休息 5 分钟吧。'
          : 'Focus complete. Take a 5-minute break.',
      'restMessage': zh
          ? '休息结束，返回今日计划。'
          : 'Break complete. Back to today’s plan.',
    };
    unawaited(_schedule(revision, deadlines));
  }

  Future<void> _schedule(int revision, Map<String, Object> deadlines) async {
    await _request;
    // Pausing or leaving while the permission dialog is open wins.
    if (revision == _revision) await _invoke('schedule', deadlines);
  }

  void elapsed(Stage stage) => unawaited(_invoke('elapsed', stage.name));
}
