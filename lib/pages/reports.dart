// SPDX-License-Identifier: MIT
// The reports of the year – the advance VAT returns with their deadlines, the annual ones – and their figures, which
// can be saved as CSV; and the trade tax multiplier they are computed with.

import 'dart:convert';
import 'dart:typed_data';

import 'package:kernoid_ui/ui.dart';

import '../api/api.g.dart';
import '../app/format.dart';
import '../app/state.dart';
import '../widgets/common.dart';
import '../widgets/files.dart';
import '../widgets/trade_tax.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  ReportItem? _open;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final state = AppScope.of(context);
    final open = _open;
    if (open != null) {
      return Loaded<Figures>(
        reload: [open.id, open.from],
        load: (api, books, state) =>
            api.report(books: books, report: open.id, from: open.from, to: open.to, lang: state.lang),
        builder: (context, figures) => PageFrame(
          title: figures.name,
          actions: [
            KButton(label: t.back, onPressed: () => setState(() => _open = null)),
            KButton(label: t.csv, onPressed: () => _csv(figures, open)),
          ],
          children: [
            Text('${date(open.from, state.lang)} – ${date(open.to, state.lang)}'),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                text: t.draft,
                style: TextStyle(color: context.k.error),
                children: [
                  TextSpan(
                    text: ' · ${figures.law}',
                    style: TextStyle(color: context.k.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            ListCard(
              child: Column(
                children: [
                  for (final field in figures.fields)
                    KListRow(
                      dense: true,
                      leading: SizedBox(width: 120, child: Mono(field.field)),
                      title: Text(field.name ?? ''),
                      trailing: Money(field.amount.value),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return PageFrame(
      title: '${t.reports} ${state.year}',
      children: [
        const TradeTaxNotice(),
        Loaded<List<ReportItem>>(
          load: (api, books, state) => api.reports(books: books, year: state.year, lang: state.lang),
          builder: (context, reports) => reports.isEmpty
              ? Muted(t.noReports)
              : ListCard(
                  child: Column(
                    children: [for (final item in reports) ReportRow(item, onOpen: () => setState(() => _open = item))],
                  ),
                ),
        ),
        const TradeTaxFacts(),
      ],
    );
  }

  Future<void> _csv(Figures figures, ReportItem item) {
    String quote(String text) => '"${text.replaceAll('"', '""')}"';
    final lines = [
      'field;name;amount',
      for (final field in figures.fields) '${field.field};${quote(field.name ?? '')};${field.amount.value}',
    ];
    return saveFile(
      context,
      '${figures.id}-${item.from}-${item.to}.csv',
      () async => Uint8List.fromList(utf8.encode('${lines.join('\n')}\n')),
    );
  }
}

/// A report of the year and its deadline. One spezado has no rules of the year for is due all the same: it says so,
/// and does not open.
class ReportRow extends StatelessWidget {
  const ReportRow(this.item, {super.key, required this.onOpen});

  final ReportItem item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = AppScope.of(context).lang;
    final missing = item.missing ?? false;
    final period =
        '${date(item.from, lang)} – ${date(item.to, lang)}'
        '${item.due == null ? '' : ' · ${t.due} ${date(item.due!, lang)}'}';
    return KListRow(
      title: Text(item.name),
      subtitle: Text(missing ? '$period\n${t.noRules(item.to.substring(0, 4))}' : period),
      trailing: missing ? null : const Icon(KIcons.chevronRight),
      onTap: missing ? null : onOpen,
    );
  }
}
