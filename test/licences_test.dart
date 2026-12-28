import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/widgets/settings/licences_card.dart';

void main() {
  test('the build files shown in the app are the ones that build espeak-ng', () {
    final shown = File('assets/licenses/espeak-ng-build.txt').readAsStringSync();
    for (final f in ['android/voice/tool/build_voice.sh', 'android/voice/tool/build_lexicon.py', 'android/voice/src/main/cpp/CMakeLists.txt']) {
      expect(shown, contains('===== $f =====\n${File(f).readAsStringSync()}'), reason: '$f changed: copy it into assets/licenses/espeak-ng-build.txt');
    }
    final script = File('android/voice/tool/build_voice.sh').readAsStringSync();
    expect(espeakSource, contains(RegExp(r'rev=(\w+)').firstMatch(script)![1]!), reason: 'the source link names the revision that is built');
    expect(shown, contains(espeakSource));
  });

  test('the GPL text is the GPL 3', () {
    expect(File('assets/licenses/GPL-3.0.txt').readAsStringSync(), contains('GNU GENERAL PUBLIC LICENSE\n                       Version 3, 29 June 2007'));
  });

  test('the runtime licences are there', () {
    expect(File('assets/licenses/ONNX-Runtime-MIT.txt').readAsStringSync(), contains('Microsoft Corporation'));
    expect(File('assets/licenses/Chaquopy-MIT.txt').readAsStringSync(), contains('Chaquo Ltd'));
    expect(File('assets/licenses/Python-3.12.txt').readAsStringSync(), contains('PYTHON SOFTWARE FOUNDATION LICENSE VERSION 2'));
  });
}
