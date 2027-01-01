// SPDX-License-Identifier: MIT

import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:kernoid_l10n/l10n/app_localizations.dart' as kit;
import 'package:kernoid_ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spezado/api/api.g.dart';
import 'package:spezado/app/state.dart';
import 'package:spezado/app/theme.dart';
import 'package:spezado/l10n/app_localizations.dart';
import 'package:spezado/pages/reports.dart';

void main() {
  Future<int> tapped(WidgetTester tester, String lang, Map<String, Object?> item) async {
    SharedPreferences.setMockInitialValues({'spezado.lang': lang});
    final state = AppState(await SharedPreferences.getInstance(), Secrets());
    var opened = 0;
    await tester.pumpWidget(
      AppScope(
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
          home: ReportRow(ReportItem.fromJson(item), onOpen: () => opened++),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(item['name']! as String));
    await tester.pumpAndSettle();
    return opened;
  }

  const report = {'id': 'de-euer', 'name': 'Anlage EÜR', 'from': '2027-01-01', 'to': '2027-12-31', 'due': '2028-07-31'};

  testWidgets('a report without rules of its year says so and does not open', (tester) async {
    expect(await tapped(tester, 'de', {...report, 'missing': true}), 0);
    expect(find.textContaining('fehlen die Regeln für 2027'), findsOneWidget);
    // It is due all the same.
    expect(find.textContaining('fällig'), findsOneWidget);
    expect(find.byIcon(KIcons.chevronRight), findsNothing);
    expect(await tapped(tester, 'en', {...report, 'missing': true}), 0);
    expect(find.textContaining('does not have the rules of 2027'), findsOneWidget);
  });

  testWidgets('any other opens, also from a spezado that does not know the field', (tester) async {
    expect(await tapped(tester, 'de', report), 1);
    expect(find.textContaining('Regeln'), findsNothing);
    expect(await tapped(tester, 'de', {...report, 'missing': false}), 1);
  });
}
