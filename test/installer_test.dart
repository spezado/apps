// SPDX-License-Identifier: MIT

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spezado/api/api.g.dart';
import 'package:spezado/app/state.dart';
import 'package:spezado/install/installer.dart';
import 'package:spezado/install/release.g.dart';

void main() {
  test('which version comes before which', () {
    expect(Installer.isOlder('0.3.0', '0.4.0'), isTrue);
    expect(Installer.isOlder('0.4.2', '0.4.10'), isTrue);
    expect(Installer.isOlder('0.4.2', '0.4.2'), isFalse);
    expect(Installer.isOlder('1.0.0', '0.9.9'), isFalse);
    expect(Installer.isOlder('local', '0.4.2'), isFalse);
  });

  test('the spezado the app installs is one it can talk to, and the one its client is made from', () {
    expect(Installer.isOlder(spezadoVersion, oldestSpezado), isFalse);
    expect(spezadoVersion, apiVersion);
  });

  test('the version of the spezado that answers', () async {
    // The tests' binding answers every request itself; these are to reach a server.
    await HttpOverrides.runWithHttpOverrides(() async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var answer = jsonEncode({
        'info': {'version': '0.4.2'},
      });
      server.listen((request) {
        request.response.write(answer);
        request.response.close();
      });
      final address = Uri.parse('http://127.0.0.1:${server.port}');
      expect(await Installer.versionAt(address), '0.4.2');
      answer = 'something else';
      expect(await Installer.versionAt(address), isNull);
      await server.close(force: true);
      expect(await Installer.versionAt(address), isNull);
    }, _Real());
  });
}

class _Real extends HttpOverrides {}
