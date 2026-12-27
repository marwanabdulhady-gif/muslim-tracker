import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:io';

import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/gamification_stats.dart';
import 'package:muslim_leader/models/user_role.dart';

/// Opens the app's Hive boxes in memory.
///
/// File-backed boxes hang here: a `put` made inside `testWidgets` starts real
/// file I/O in the fake-async zone, which never finishes once the test ends, so
/// the box stays locked and closing or deleting it waits forever.
Future<void> openTestBoxes() async {
  FlutterSecureStorage.setMockInitialValues({});
  if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(UserRoleAdapter());
  if (!Hive.isAdapterRegistered(1)) Hive.registerAdapter(PrayerDetailsAdapter());
  if (!Hive.isAdapterRegistered(2)) Hive.registerAdapter(DailyEntryAdapter());
  if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(GamificationStatsAdapter());
  await Hive.openBox('settings', bytes: Uint8List(0));
  await Hive.openBox('user_docs', bytes: Uint8List(0));
  await Hive.openBox('journal', bytes: Uint8List(0));
  await Hive.openBox<DailyEntry>('daily_entries', bytes: Uint8List(0));
  await Hive.openBox<GamificationStats>('gamification_stats', bytes: Uint8List(0));
}

/// The app's clock standing at [at] from the very first frame. The stream alone
/// comes a moment later, and until then the app would go by the real hour: a
/// test run at dawn would meet the good-morning page.
List<Override> clockAt(DateTime at) => [
      timeProvider.overrideWithValue(at),
      nowProvider.overrideWith((ref) => Stream.value(at)),
    ];

class TestHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return _TestHttpClient();
  }
}

class _TestHttpClient extends Fake implements HttpClient {
  @override
  bool autoUncompress = false;

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    // Fonts are bundled in assets — no font download should ever happen.
    // Leave any stray fonts.gstatic.com request pending (as on a slow network)
    // so a regression back to runtime font fetching fails loudly, not offline.
    if (url.host == 'fonts.gstatic.com') return Completer<HttpClientRequest>().future;
    return Future.value(_TestHttpClientRequest());
  }
}

class _TestHttpClientRequest extends Fake implements HttpClientRequest {
  @override
  HttpHeaders get headers => _TestHttpHeaders();

  @override
  bool get followRedirects => true;

  @override
  set followRedirects(bool value) {}

  @override
  int get maxRedirects => 5;

  @override
  set maxRedirects(int value) {}

  @override
  int get contentLength => 0;

  @override
  set contentLength(int value) {}

  @override
  bool get persistentConnection => false;

  @override
  set persistentConnection(bool value) {}

  @override
  bool get bufferOutput => true;

  @override
  set bufferOutput(bool value) {}

  @override
  Future<HttpClientResponse> close() async {
    return _TestHttpClientResponse();
  }
}

class _TestHttpClientResponse extends Fake implements HttpClientResponse {
  @override
  int get statusCode => 200;

  @override
  int get contentLength => 0;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(void Function(List<int> event)? onData,
      {Function? onError, void Function()? onDone, bool? cancelOnError}) {
    return const Stream<List<int>>.empty().listen(onData,
        onError: onError, onDone: onDone, cancelOnError: cancelOnError);
  }
}

class _TestHttpHeaders extends Fake implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
  
  @override
  List<String>? operator [](String name) => [];
}
