import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/services/local_coach.dart';

/// Downloads from a small server on this machine: the file isn't a real model,
/// so loading it must end in a clean error.
void main() {
  late Directory dir;
  late HttpServer server;
  late Completer<void> gate; // the server sends the second half after this
  final ranges = <String?>[];
  final body = Uint8List(4 * 1024 * 1024);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('models');
    Hive.init('${dir.path}/hive');
    final box = await Hive.openBox('settings');
    gate = Completer<void>();
    ranges.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((q) async {
      final range = q.headers.value('range');
      ranges.add(range);
      final from = range == null ? 0 : int.parse(RegExp(r'\d+').firstMatch(range)![0]!);
      q.response.headers.set('etag', '"v1"');
      q.response.headers.set('accept-ranges', 'bytes');
      if (from > 0) {
        q.response.statusCode = 206;
        q.response.headers.set('content-range', 'bytes $from-${body.length - 1}/${body.length}');
      }
      q.response.contentLength = q.method == 'HEAD' ? body.length : body.length - from;
      try {
        if (q.method != 'HEAD') {
          final half = from + (body.length - from) ~/ 2;
          q.response.add(Uint8List.sublistView(body, from, half));
          await q.response.flush();
          await gate.future;
          q.response.add(Uint8List.sublistView(body, half));
        }
        await q.response.close();
      } catch (_) {} // cancelled by the app
    });
    await box.put('localCustomModels', [
      {'id': 'c_test', 'name': 'test', 'uri': 'http://127.0.0.1:${server.port}/test.gguf'},
    ]);
    await box.put('localModel', 'c_test');
  });

  tearDown(() async {
    if (!gate.isCompleted) gate.complete();
    await server.close(force: true);
    await Hive.close();
    await dir.delete(recursive: true);
  });

  Future<void> until(bool Function() ok) async {
    for (var i = 0; i < 400 && !ok(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(ok(), isTrue);
  }

  test('a download carries on after the coach page is closed', () async {
    final n = LocalCoachNotifier(folder: '${dir.path}/m');
    await n.open();
    expect(n.state.stage, LocalStage.absent);
    final done = n.download();
    await until(() => (n.state.fraction ?? 0) > 0.2);
    await n.release(); // page closed
    expect(n.state.stage, LocalStage.downloading);
    gate.complete();
    await done;
    expect(n.state.stage, LocalStage.idle); // on the phone, not in memory
    expect(await n.downloadedBytes(n.model), body.length);

    await n.open(); // not a real model
    expect(n.state.stage, LocalStage.error);
    await n.remove();
    expect(n.state.stage, LocalStage.absent);
    expect(await n.downloadedBytes(n.model), isNull);
    n.dispose();
  });

  test('a stopped download carries on from where it was, and can be deleted', () async {
    final n = LocalCoachNotifier(folder: '${dir.path}/m');
    unawaited(n.download());
    await until(() => (n.state.fraction ?? 0) > 0.2);
    n.cancelDownload();
    expect(n.state.stage, LocalStage.absent);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(n.state.stage, LocalStage.absent);
    gate.complete();
    await n.download();
    expect(await n.downloadedBytes(n.model), body.length);
    expect(ranges.whereType<String>(), isNotEmpty);
    await n.remove();
    expect(Directory('${dir.path}/m').listSync(recursive: true).whereType<File>().where((f) => f.lengthSync() > 1000), isEmpty);
    n.dispose();
  });
}
