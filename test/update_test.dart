// SPDX-License-Identifier: MIT
// What the app does when putting the new spezado in the place of the earlier one does not go through.

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kernoid_ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spezado/app/app.dart';
import 'package:spezado/app/state.dart';
import 'package:spezado/install/installer.dart';
import 'package:spezado/install/release.g.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory support;

  setUp(() {
    support = Directory(Directory.systemTemp.createTempSync('spezado-test-').resolveSymbolicLinksSync());
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => support.path,
    );
  });
  tearDown(() => support.deleteSync(recursive: true));

  /// Installs with this answer to the download and returns what went wrong.
  Future<String> failure(Stream<List<int>> Function() body) async {
    final client = MockClient.streaming((_, _) async => http.StreamedResponse(body(), 200, contentLength: 1000));
    final installer = Installer(patience: const Duration(milliseconds: 100));
    try {
      await http.runWithClient(installer.install, () => client);
    } on InstallException catch (error) {
      expect(await installer.binary(), isNull);
      return error.message;
    }
    fail('installed');
  }

  test('a download that breaks off, stalls or is another file is said and leaves nothing installed', () async {
    Stream<List<int>> brokenOff() async* {
      yield [1, 2, 3];
      throw http.ClientException('Connection closed while receiving data', Uri.parse('https://elsewhere/?signed'));
    }

    expect(
      await failure(brokenOff),
      allOf(endsWith('Connection closed while receiving data'), isNot(contains('signed'))),
    );
    expect(await failure(() => StreamController<List<int>>().stream), contains('no answer'));
    expect(await failure(() => Stream.value([1, 2, 3])), contains('the checksum does not match'));
  }, skip: Installer.platform == null);

  test('an earlier spezado of its own that still runs is found beside the new one, and ended', () async {
    final installer = Installer(port: 1);
    Directory('${support.path}/spezado/$spezadoVersion').createSync(recursive: true);
    Directory('${support.path}/spezado/0.1.0').createSync();
    expect(await installer.runsOlder(), isFalse);
    final program = await File('/bin/sleep').copy('${support.path}/spezado/0.1.0/spezado');
    // macOS ends a copy of a program of its own unless it is signed anew.
    await Process.run('codesign', ['-f', '-s', '-', program.path]);
    final process = await Process.start(program.path, ['60']);
    // Just started, a process may still have the name of the one that starts it.
    for (var i = 0; i < 50 && !await installer.runsOlder(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(await installer.runsOlder(), isTrue);
    await installer.stopOlder();
    expect(await process.exitCode, isNot(0));
    expect(await installer.runsOlder(), isFalse);
  }, skip: !Platform.isMacOS);

  testWidgets('the page to update says what went wrong, whatever it was, and can be tried again', (tester) async {
    SharedPreferences.setMockInitialValues({'spezado.lang': 'en'});
    final state = AppState(await SharedPreferences.getInstance(), Secrets(), installer: _Failing())..outdated = '0.5.0';
    await tester.pumpWidget(SpezadoApp(state: state));
    await tester.pump();
    final update = find.widgetWithText(KButton, 'Update');
    await tester.ensureVisible(update);
    await tester.tap(update);
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('spezado could not be installed: '), findsOneWidget);
    expect(find.byType(KProgressBar), findsNothing);
    expect(tester.widget<KButton>(update).onPressed, isNotNull);
  });

  test('a token the person refuses the app is none', () async {
    const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
    messenger.setMockMethodCallHandler(channel, (_) async => throw PlatformException(code: '-128'));
    expect(await Secrets().token(), isNull);
  });
}

class _Failing extends Installer {
  @override
  bool get supported => true;

  @override
  Future<File> install({void Function(double share)? progress}) async =>
      throw const ProcessException('tar', [], 'not there');
}
