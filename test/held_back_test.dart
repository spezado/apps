// SPDX-License-Identifier: MIT

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kernoid_ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spezado/api/api.g.dart';
import 'package:spezado/api/transport.dart';
import 'package:spezado/app/app.dart';
import 'package:spezado/app/state.dart';
import 'package:spezado/pages/overview.dart';

void main() {
  /// The whole app on books with `held`, which are gone from the answer once `gone` says so; the pages fail to read,
  /// which the notice does not depend on.
  Future<AppState> show(WidgetTester tester, String lang, Object? held, {bool Function()? gone, Size? size}) async {
    await tester.binding.setSurfaceSize(size ?? const Size(1280, 860));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({'spezado.lang': lang});
    final client = MockClient((request) async {
      if (request.url.path != '/api/v1/books') return http.Response('{"error":"not here"}', 404);
      final books = [
        {'id': 'b', 'owner_name': 'Ada', 'held_back': (gone?.call() ?? false) ? null : held},
      ];
      return http.Response.bytes(utf8.encode(jsonEncode(books)), 200);
    });
    final state = AppState(await SharedPreferences.getInstance(), Secrets())
      ..api = SpezadoApi(Transport(Uri.parse('http://127.0.0.1'), client: client));
    await state.loadBooks();
    await tester.pumpWidget(SpezadoApp(key: UniqueKey(), state: state));
    await tester.pumpAndSettle();
    return state;
  }

  const held = [
    {'name': 'Laptop', 'events': 1, 'until': '2028-01-02'},
    {'name': 'Phone', 'events': 3, 'until': null},
  ];

  testWidgets('every page says which device dated entries ahead, how many and up to when', (tester) async {
    final state = await show(tester, 'en', held);
    for (final page in Screen.values) {
      state.go(page);
      await tester.pumpAndSettle();
      expect(find.text('Entries in these books are dated in the future'), findsOneWidget, reason: '$page');
      expect(find.text('Laptop: 1 entry, dated up to 2028-01-02'), findsOneWidget, reason: '$page');
      expect(find.text('Phone: 3 entries, dated after the year 9999'), findsOneWidget, reason: '$page');
    }
  });

  testWidgets('in German, with the date as people write it', (tester) async {
    await show(tester, 'de', held);
    expect(find.text('Laptop: 1 Eintrag, datiert bis 02.01.2028'), findsOneWidget);
    expect(find.text('Phone: 3 Einträge, datiert nach dem Jahr 9999'), findsOneWidget);
  });

  testWidgets('nothing where no entry is, and from a spezado before 0.7', (tester) async {
    for (final none in [const <Object?>[], null]) {
      await show(tester, 'en', none);
      expect(find.textContaining('dated in the future'), findsNothing);
    }
  });

  testWidgets('goes once their time has come', (tester) async {
    var gone = false;
    final state = await show(tester, 'en', held, gone: () => gone);
    gone = true;
    state.go(Screen.journal);
    await tester.pumpAndSettle();
    expect(find.textContaining('dated in the future'), findsNothing);
  });

  testWidgets('leaves the page its room in a small window, with many devices', (tester) async {
    final many = [
      for (var i = 0; i < 40; i++) {'name': 'Device $i', 'events': 2, 'until': '2028-01-02'},
    ];
    await show(tester, 'de', many, size: const Size(420, 600));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(OverviewPage)).height, greaterThan(200));
  });
}
