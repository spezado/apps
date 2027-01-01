// SPDX-License-Identifier: MIT
// The trade tax multiplier of the municipality by the time it applies, changed from a date on – and, for the top of the
// page, a notice where one is below what the law allows: what that means and what to do.

import 'package:kernoid_ui/ui.dart';

import '../api/api.g.dart';
import '../app/format.dart';
import '../app/state.dart';
import 'common.dart';

/// Says from when a multiplier is too low; nothing where none is.
class TradeTaxNotice extends StatelessWidget {
  const TradeTaxNotice({super.key});

  @override
  Widget build(BuildContext context) => Loaded<TradeTaxView>(
    load: (api, books, state) => api.tradeTax(books: books),
    builder: (context, view) {
      final lang = AppScope.of(context).lang;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final period in periodsOf(view))
            if (period.tooLowFrom case final from?)
              Failure(context.t.multiplierTooLow('${period.multiplier}', date(from, lang), '${leastOn(view, from)}')),
        ],
      );
    },
  );
}

class TradeTaxFacts extends StatefulWidget {
  const TradeTaxFacts({super.key});

  @override
  State<TradeTaxFacts> createState() => _TradeTaxFactsState();
}

class _TradeTaxFactsState extends State<TradeTaxFacts> {
  ({String from, bool subject})? _form;
  final _multiplier = TextEditingController();
  final _key = GlobalKey<FormState>();

  @override
  void dispose() {
    _multiplier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final lang = AppScope.of(context).lang;
    return Loaded<TradeTaxView>(
      load: (api, books, state) => api.tradeTax(books: books),
      builder: (context, view) {
        final periods = periodsOf(view);
        final tooLow = periods.where((period) => period.tooLowFrom != null).toList();
        final form = _form;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading(t.tradeTaxMultiplier),
            if (periods.isNotEmpty)
              ListCard(
                child: Column(
                  children: [
                    for (final period in periods)
                      KListRow(
                        dense: true,
                        title: Text(
                          period.to == null
                              ? t.since(date(period.from, lang))
                              : '${date(period.from, lang)} – ${date(period.to!, lang)}',
                        ),
                        trailing: Text(period.multiplier == null ? t.noTradeTax : '${period.multiplier} %'),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            if (form == null)
              ButtonRow([KButton(label: t.change, onPressed: () => _change(view, periods, tooLow))])
            else
              Panel(
                child: Form(
                  key: _key,
                  child: FormColumn(
                    children: [
                      DateField(
                        label: t.validFrom,
                        value: form.from,
                        onChanged: (value) => setState(() => _form = (from: value, subject: _form!.subject)),
                      ),
                      KToggleRow(
                        checkbox: true,
                        title: Text(t.subjectToTradeTax),
                        value: form.subject,
                        onChanged: (value) => setState(() => _form = (from: _form!.from, subject: value)),
                      ),
                      if (form.subject)
                        Input(
                          label: switch (leastOn(view, form.from)) {
                            null => t.multiplier,
                            final least => t.multiplierPercent('$least'),
                          },
                          controller: _multiplier,
                          number: true,
                          validator: (value) {
                            final least = leastOn(view, _form!.from) ?? 1;
                            final multiplier = int.tryParse(value);
                            return multiplier == null || multiplier < least ? t.multiplierLeast('$least') : null;
                          },
                        ),
                      Muted(t.multiplierHint),
                      ButtonRow([
                        KButton(label: t.cancel, onPressed: () => setState(() => _form = null)),
                        KButton(label: t.apply, onPressed: _apply, tone: KTone.primary),
                      ]),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Offers the day from which the multiplier has to change, if there is one, else the first of the year shown.
  void _change(TradeTaxView view, List<TradeTaxPeriod> periods, List<TradeTaxPeriod> tooLow) {
    final year = '${AppScope.read(context).year}-01-01';
    final first = periods.firstOrNull?.from ?? year;
    _multiplier.clear();
    setState(
      () => _form = (
        from: tooLow.firstOrNull?.tooLowFrom ?? (year.compareTo(first) < 0 ? first : year),
        subject: view.multiplier != null || tooLow.isNotEmpty,
      ),
    );
  }

  Future<void> _apply() async {
    final form = _form;
    if (form == null || !_key.currentState!.validate()) return;
    final state = AppScope.read(context);
    final body = TradeTax(from: form.from, multiplier: form.subject ? int.parse(_multiplier.text.trim()) : null);
    if (await act(context, () => state.api!.changeTradeTax(books: state.books!, body: body))) {
      if (mounted) setState(() => _form = null);
      state.changed();
    }
  }
}

/// The periods of a view; a spezado before 0.6.1 tells only the multiplier of today.
List<TradeTaxPeriod> periodsOf(TradeTaxView view) {
  final periods = view.periods ?? const [];
  if (periods.isNotEmpty || view.from == null) return periods;
  return [TradeTaxPeriod(from: view.from!, multiplier: view.multiplier)];
}

/// The least multiplier on a day: the last set on or before it. Null from a spezado before 0.6.1, which does not tell
/// it, but refuses one that is too low.
int? leastOn(TradeTaxView view, String day) {
  final least = view.least ?? const [];
  return (least.where((l) => l.from.compareTo(day) <= 0).lastOrNull ?? least.firstOrNull)?.multiplier;
}
