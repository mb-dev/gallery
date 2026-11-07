import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/gallery/debug/live_log.dart';
import 'package:logging/logging.dart';

void main() {
  const fast = Duration(milliseconds: 5);
  late HttpServer server;
  late List<String> received;
  late int failuresLeft;

  LogRecord record(String message) => LogRecord(Level.INFO, message, 'Test');

  setUp(() async {
    received = [];
    failuresLeft = 0;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      if (failuresLeft > 0) {
        failuresLeft--;
        request.response.statusCode = 500;
      } else {
        received.add(body);
      }
      await request.response.close();
    });
    addTearDown(() => server.close(force: true));
  });

  LiveLogSender sender() =>
      LiveLogSender(Uri.parse('http://127.0.0.1:${server.port}/log'), 'main', flushDelay: fast, retryDelay: fast);

  Future<void> waitFor(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(fast);
    }
  }

  test('sends lines in one batch', () async {
    sender()
      ..add(record('one'))
      ..add(record('two'));

    await waitFor(() => received.isNotEmpty);

    expect(received, hasLength(1));
    expect(received.single, contains('| INFO | main | Test | one'));
    expect(received.single, contains('| INFO | main | Test | two'));
  });

  test('keeps lines and tries again when the receiver fails', () async {
    failuresLeft = 2;
    sender().add(record('kept'));

    await waitFor(() => received.isNotEmpty);

    expect(received.single, contains('kept'));
  });

  test('stays quiet about a receiver that is not there', () async {
    final port = server.port;
    await server.close(force: true);
    final offline = LiveLogSender(Uri.parse('http://127.0.0.1:$port/log'), 'main', flushDelay: fast, retryDelay: fast);

    offline.add(record('lost'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });

  test('puts the error and stack on the line', () {
    final line = formatLiveLogLine(
      LogRecord(Level.SEVERE, 'failed', 'Test', 'boom', StackTrace.fromString('#0 here')),
      'bg',
    );

    expect(line, endsWith('| SEVERE | bg | Test | failed | boom\n#0 here'));
  });
}
