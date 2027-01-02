// SPDX-License-Identifier: MIT
// What the app does when putting the new spezado in the place of the earlier one does not go through.
//
// These tests start programs, which takes seconds on a busy computer. None of them expects something within a fixed time:
// where the app is to react at once, it is given a long time to wait and must not use it up.

@Timeout(Duration(minutes: 3))
library;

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
  Future<String> failure(Stream<List<int>> Function() body, {Duration patience = const Duration(minutes: 1)}) async {
    final client = MockClient.streaming((_, _) async => http.StreamedResponse(body(), 200, contentLength: 1000));
    final installer = Installer(patience: patience);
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
    expect(
      await failure(() => StreamController<List<int>>().stream, patience: const Duration(milliseconds: 100)),
      contains('no answer'),
    );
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
    final process = await Process.start(program.path, ['600']);
    // Just started, a process may still have the name of the one that starts it.
    for (var i = 0; i < 600 && !await installer.runsOlder(); i++) {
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

  /// A spezado that does this when it starts; each start leaves a line in `starts`, what it sets at login in `login`.
  /// The app waits for it for `patience`.
  Installer program(String does, {Duration patience = const Duration(minutes: 1)}) {
    final file = File('${support.path}/program')
      ..writeAsStringSync(
        '#!/bin/sh\n'
        'if [ "\$1" = autostart ]; then echo "\$2" > "${support.path}/login"; exit; fi\n'
        'echo "\$\$" >> "${support.path}/starts"\n$does\n',
      );
    Process.runSync('chmod', ['+x', file.path]);
    return Installer(binaryOverride: file.path, port: 1, patience: patience, prompt: const Duration(milliseconds: 300));
  }

  List<String> starts() => File('${support.path}/starts').readAsLinesSync();

  Future<AppState> app(Installer installer) async {
    SharedPreferences.setMockInitialValues({'spezado.lang': 'en', 'spezado.address': '${installer.address}'});
    return AppState(await SharedPreferences.getInstance(), Secrets(), installer: installer);
  }

  Future<InstallException> wrong(Future<void> Function() run) async {
    try {
      await run();
    } on InstallException catch (error) {
      return error;
    }
    fail('went through');
  }

  // As spezado 0.6.0 says it.
  const refused =
      r'printf "Error: /books\n\nCaused by:\n    the key store of this system: the Keychain: refused\n" >&2; exit 1';

  test('a spezado that is refused its key says so at once, and is started again by the next try', () async {
    final installer = program(refused);
    final state = await app(installer);
    final waited = Stopwatch()..start();
    for (var tries = 1; tries <= 2; tries++) {
      final error = await wrong(() => state.update(atLogin: true));
      expect(error, isA<KeychainException>().having((error) => error.refused, 'refused', isTrue));
      expect(state.keychain?.refused, isTrue);
      expect(starts(), hasLength(tries));
    }
    // Both tries together took less than the app waits for a single answer: it did not wait for one.
    expect(waited.elapsed, lessThan(installer.patience));
  }, skip: !Platform.isMacOS);

  test('a spezado that ends for another reason says its own', () async {
    final error = await wrong(
      () async => (await app(program('echo "the port is taken" >&2; exit 1'))).update(atLogin: true),
    );
    expect(error, isNot(isA<KeychainException>()));
    expect(error.message, 'the port is taken');
  }, skip: Platform.isWindows);

  test('a spezado that waits for the keychain is not started twice, and paired with once it answers', () async {
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (_) async => null,
    );
    final installer = program('exec sleep 600', patience: const Duration(seconds: 2));
    final state = await app(installer);
    addTearDown(() => starts().map(int.parse).forEach(Process.killPid));
    final told = <bool?>[];
    state.addListener(() => told.add(state.keychain?.refused));
    final error = await wrong(() => state.update(atLogin: false));
    expect(error, isA<KeychainException>().having((error) => error.refused, 'refused', isFalse));
    expect(told, contains(false));
    // It was started, but may not have got as far as saying so.
    while (!File('${support.path}/starts').existsSync() || starts().isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    // Only now the person allows it.
    final answers = MockClient((request) async {
      return switch (request.url.path) {
        '/api/v1/openapi.json' => http.Response('{"info": {"version": "$spezadoVersion"}}', 200),
        '/api/v1/pair' => http.Response('{"device": "app", "name": "app", "token": "token"}', 200),
        '/api/v1/books' => http.Response('[]', 200),
        _ => http.Response('', 404),
      };
    });
    await http.runWithClient(() => state.update(atLogin: false), () => answers);
    expect(starts(), hasLength(1));
    expect(state.keychain, isNull);
    expect(state.paired, isTrue);
    expect(File('${support.path}/login').readAsStringSync().trim(), 'off');
    await state.unpair();
  }, skip: !Platform.isMacOS);

  testWidgets('the pages say what to do about the keychain', (tester) async {
    for (final (refused, text) in [(true, 'did not get the key of your books'), (false, 'does not answer yet')]) {
      final installer = _Keychain(refused: refused);
      SharedPreferences.setMockInitialValues({'spezado.lang': 'en'});
      final state = AppState(await SharedPreferences.getInstance(), Secrets(), installer: installer)
        ..outdated = '0.5.0';
      await tester.pumpWidget(SpezadoApp(key: UniqueKey(), state: state));
      await tester.pump();
      if (Platform.isMacOS) expect(find.textContaining('macOS may ask whether'), findsOneWidget);
      final update = find.widgetWithText(KButton, 'Update');
      await tester.ensureVisible(update);
      await tester.tap(update);
      await tester.pump();
      await tester.pump();
      expect(find.textContaining(text), findsOneWidget);
      expect(find.textContaining('could not be installed'), findsNothing);
      expect(tester.widget<KButton>(update).onPressed, isNotNull);
    }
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

class _Keychain extends _Failing {
  _Keychain({required this.refused});

  final bool refused;

  @override
  Future<File> install({void Function(double share)? progress}) async =>
      throw refused ? const KeychainException.refused() : const KeychainException.asking();
}
