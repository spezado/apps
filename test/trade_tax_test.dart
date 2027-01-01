// SPDX-License-Identifier: MIT

import 'dart:convert';

import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kernoid_l10n/l10n/app_localizations.dart' as kit;
import 'package:kernoid_ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spezado/api/api.g.dart';
import 'package:spezado/api/transport.dart';
import 'package:spezado/app/state.dart';
import 'package:spezado/app/theme.dart';
import 'package:spezado/l10n/app_localizations.dart';
import 'package:spezado/widgets/trade_tax.dart';

void main() {
  const least = [
    {'from': '2026-01-01', 'multiplier': 200},
    {'from': '2027-01-01', 'multiplier': 280},
  ];
  const kept = {
    'from': '2026-01-01',
    'multiplier': 250,
    'periods': [
      {'from': '2026-01-01', 'to': null, 'multiplier': 250, 'too_low_from': '2027-01-01'},
    ],
    'least': least,
  };
  const changed = {
    'from': '2027-01-01',
    'multiplier': 300,
    'periods': [
      {'from': '2026-01-01', 'to': '2026-12-31', 'multiplier': 250, 'too_low_from': null},
      {'from': '2027-01-01', 'to': null, 'multiplier': 300, 'too_low_from': null},
    ],
    'least': least,
  };

  /// Shows the field and its notice on a spezado that answers `before`, and `changed` once something was sent, which is
  /// returned.
  Future<List<Object?>> show(WidgetTester tester, String lang, Map<String, Object?> before) async {
    SharedPreferences.setMockInitialValues({'spezado.lang': lang});
    final books = {'id': 'b', 'name': 'Beispiel GmbH', 'events': 1};
    final sent = <Object?>[];
    final client = MockClient((request) async {
      final Object? answer;
      if (request.url.path == '/api/v1/books') {
        answer = <Object?>[];
      } else if (request.method == 'PUT') {
        sent.add(jsonDecode(request.body));
        answer = sent.last;
      } else {
        answer = sent.isEmpty ? before : changed;
      }
      return http.Response.bytes(utf8.encode(jsonEncode(answer)), 200);
    });
    final state = _State(await SharedPreferences.getInstance(), BooksSummary.fromJson(books))
      ..year = 2027
      ..api = SpezadoApi(Transport(Uri.parse('http://127.0.0.1'), client: client));
    await tester.pumpWidget(
      AppScope(
        key: UniqueKey(),
        state: state,
        child: KApp(
          onGenerateTitle: (_) => 'spezado',
          mode: KThemeMode.light,
          brand: spezadoBrand,
          supportedLocales: [Locale(lang)],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            kit.AppLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const SingleChildScrollView(child: Column(children: [TradeTaxNotice(), TradeTaxFacts()])),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return sent;
  }

  testWidgets('a multiplier too low from 2027 is named, and a new one from then on at least the least', (tester) async {
    final sent = await show(tester, 'de', kept);
    expect(find.textContaining('Der Hebesatz von 250 % ist ab 01.01.2027 zu niedrig'), findsOneWidget);
    expect(find.textContaining('mindestens 280 %'), findsOneWidget);
    expect(find.text('seit 01.01.2026'), findsOneWidget);

    await tester.tap(find.text('Ändern'));
    await tester.pumpAndSettle();
    // The day it has to change from is offered, and the least of its year.
    expect(find.text('2027-01-01'), findsOneWidget);
    final field = find.widgetWithText(KTextFormField, 'Hebesatz in Prozent (mindestens 280)');
    await tester.enterText(field, '279');
    await tester.ensureVisible(find.text('Übernehmen'));
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(find.text('Eine ganze Zahl, mindestens 280'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.enterText(field, '300');
    await tester.ensureVisible(find.text('Übernehmen'));
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(sent, [
      {'from': '2027-01-01', 'multiplier': 300},
    ]);
    expect(find.textContaining('zu niedrig'), findsNothing);
    expect(find.text('01.01.2026 – 31.12.2026'), findsOneWidget);
    expect(find.text('300 %'), findsOneWidget);
  });

  testWidgets('the least follows the day it is to apply from', (tester) async {
    await show(tester, 'en', kept);
    expect(find.textContaining('The trade tax multiplier of 250 % is too low from 2027-01-01'), findsOneWidget);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(KTextFormField, 'Valid from'), '2026-07-01');
    await tester.pumpAndSettle();
    expect(find.text('Multiplier in percent (at least 200)'), findsOneWidget);
  });

  testWidgets('a spezado that tells only the multiplier of today is shown as before', (tester) async {
    await show(tester, 'en', {'from': '2026-01-01', 'multiplier': 410});
    expect(find.text('since 2026-01-01'), findsOneWidget);
    expect(find.text('410 %'), findsOneWidget);
    expect(find.textContaining('too low'), findsNothing);
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(KTextFormField, 'Multiplier in percent'), findsOneWidget);
    await show(tester, 'en', {'from': '2026-01-01', 'multiplier': null});
    expect(find.text('no trade tax'), findsOneWidget);
  });
}

/// The state with its books, whatever spezado lists.
class _State extends AppState {
  _State(SharedPreferences preferences, this._books) : super(preferences, Secrets());

  final BooksSummary _books;

  @override
  BooksSummary? get current => _books;
}
