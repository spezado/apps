// SPDX-License-Identifier: MIT
// An app updated on a device whose spezado an earlier version of the app installed: it replaces that one with the
// release it comes with, on the same books. Give the folder of spezado 0.3.0, unpacked from its release:
//
//   SPEZADO_KEYCHAIN=0 flutter test integration_test/update_test.dart -d macos \
//     --dart-define=SPEZADO_OLD=/path/to/spezado-0.3.0-… --dart-define=SPEZADO_DIR=/tmp/ws \
//     --dart-define=SPEZADO_PORT=8054
//
// It puts 0.3.0 where the app installs spezado and forgets the app's settings and token: not for a device whose app is
// in use. The new spezado keeps running afterwards.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kernoid_ui/ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spezado/api/api.g.dart';
import 'package:spezado/api/transport.dart';
import 'package:spezado/app/app.dart';
import 'package:spezado/app/state.dart';
import 'package:spezado/install/installer.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final pictures = Directory.systemTemp.createTempSync('spezado-pictures-');

  Future<void> picture(WidgetTester tester, String name) async {
    await settle(tester);
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('${pictures.path}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> until(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(finder, findsWidgets);
  }

  testWidgets('replaces the spezado it installed before, on the same books', (tester) async {
    const old = String.fromEnvironment('SPEZADO_OLD');
    const directory = String.fromEnvironment('SPEZADO_DIR');
    const port = int.fromEnvironment('SPEZADO_PORT');
    expect([old, directory], isNot(contains('')), reason: 'pass SPEZADO_OLD and SPEZADO_DIR');
    final address = Uri.parse('http://127.0.0.1:$port');
    expect(await Installer.answers(address), isFalse, reason: 'the port must be free');

    // As the app 0.2.0 left it: 0.3.0 installed, running, paired, with books in it.
    final home = Directory('${(await getApplicationSupportDirectory()).path}/spezado/0.3.0');
    await home.create(recursive: true);
    final program = await File('$old/spezado').copy('${home.path}/spezado');
    const code = '0123456789abcdef01234567';
    await Process.start(
      program.path,
      ['--dir', directory, 'tray', '--port', '$port'],
      environment: {'SPEZADO_PAIRING_CODE': code},
      mode: ProcessStartMode.detached,
    );
    for (var i = 0; i < 80 && !await Installer.answers(address); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    expect(await Installer.versionAt(address), '0.3.0');
    final paired = await SpezadoApi(Transport(address)).pair(
      body: const PairRequest(code: code, name: 'update test'),
    );
    final before = SpezadoApi(Transport(address, token: paired.token));
    await before.setUp(
      body: const SetUp(
        name: 'Erika Mustermann',
        from: '2026-01-01',
        accounting: 'de-cash-basis',
        chart: 'de-skr03',
        vatScheme: 'de-regular',
        vatBasis: 'cash',
        vatPeriod: 'quarter',
      ),
    );
    final books = (await before.books()).single.id;
    final preferences = await SharedPreferences.getInstance();
    await preferences.clear();
    await preferences.setString('spezado.lang', 'en');
    await preferences.setString('spezado.address', '$address');
    await Secrets().setToken(paired.token);

    final state = (await tester.runAsync(AppState.load))!;
    await tester.pumpWidget(SpezadoApp(state: state));
    await until(tester, find.text('Update spezado'));
    expect(state.outdated, '0.3.0');
    await picture(tester, '01-update');
    await tester.tap(find.text('Start spezado when I log in'));
    await settle(tester);
    await tester.tap(find.widgetWithText(KButton, 'Update'));
    await until(tester, find.text('Next advance VAT return'));
    await picture(tester, '02-updated');
    expect(await tester.runAsync(() => Installer.versionAt(address)), state.installer.version);
    expect(state.books, books, reason: 'the same books');
    // ignore: avoid_print
    print('PICTURES ${pictures.path}');
  });
}
