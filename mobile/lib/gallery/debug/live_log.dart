import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';

// Personal test builds only: streams log lines to a machine on the same tailnet, so a background run can be read while
// it happens instead of from a log exported afterwards. Without --dart-define=LIVE_LOG_URL=... nothing here runs.

const _liveLogUrl = String.fromEnvironment('LIVE_LOG_URL');

var _started = false;

void startLiveLog() {
  if (_liveLogUrl.isEmpty || _started) {
    return;
  }
  _started = true;
  final sender = LiveLogSender(Uri.parse(_liveLogUrl), Isolate.current.debugName ?? 'isolate');
  Logger.root.onRecord.listen(sender.add);
}

class LiveLogSender {
  static const _maxLines = 5000;

  final Uri _url;
  final String _source;
  final Duration _flushDelay;
  final Duration _retryDelay;
  final HttpClient _client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  final List<String> _lines = [];

  Timer? _timer;
  var _sending = false;

  LiveLogSender(
    this._url,
    this._source, {
    this._flushDelay = const Duration(seconds: 2),
    this._retryDelay = const Duration(seconds: 10),
  });

  void add(LogRecord record) {
    _lines.add(formatLiveLogLine(record, _source));
    if (_lines.length > _maxLines) {
      _lines.removeRange(0, _lines.length - _maxLines);
    }
    _schedule(_flushDelay);
  }

  // A one-shot timer, so an idle isolate has nothing keeping it alive
  void _schedule(Duration delay) {
    if (_timer == null && !_sending) {
      _timer = Timer(delay, () => unawaited(_flush()));
    }
  }

  // Failures stay silent: logging one would feed back into this sender
  Future<void> _flush() async {
    _timer = null;
    if (_lines.isEmpty) {
      return;
    }
    _sending = true;
    final batch = [..._lines];
    _lines.clear();
    var sent = false;
    try {
      final request = await _client.postUrl(_url);
      request.headers.contentType = ContentType.text;
      request.add(utf8.encode('${batch.join('\n')}\n'));
      final response = await request.close();
      await response.drain<void>();
      sent = response.statusCode < 300;
    } catch (_) {
      sent = false;
    }
    _sending = false;
    if (!sent) {
      _lines.insertAll(0, batch);
      _schedule(_retryDelay);
    } else if (_lines.isNotEmpty) {
      _schedule(_flushDelay);
    }
  }
}

@visibleForTesting
String formatLiveLogLine(LogRecord r, String source) {
  final error = r.error == null ? '' : ' | ${r.error}';
  final stack = r.stackTrace == null ? '' : '\n${r.stackTrace}';
  return '${r.time.toIso8601String()} | ${r.level.name} | $source | ${r.loggerName} | ${r.message}$error$stack';
}
