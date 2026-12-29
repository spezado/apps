// SPDX-License-Identifier: MIT
// Documents: a file read in – an e-invoice, or a receipt by its text, with its booking proposal; anything else filed to
// book by hand – and the
// documents recorded, each with its original, found by the words in them.

import 'package:kernoid_ui/ui.dart';

import '../api/api.g.dart';
import '../app/format.dart';
import '../app/state.dart';
import '../widgets/account_picker.dart';
import '../widgets/common.dart';
import '../widgets/files.dart';

class DocumentsPage extends StatefulWidget {
  const DocumentsPage({super.key});

  @override
  State<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends State<DocumentsPage> {
  String _side = 'purchase';
  String _payment = 'bank';
  ReadDocument? _read;
  String _date = today();
  final _text = TextEditingController();
  final _typed = TextEditingController();
  String _search = '';

  /// For a receipt read by its text: the accounts, and the one to book on.
  List<AccountView> _accounts = const [];
  String _account = '';

  /// The contact of an e-invoice's other party: one there is, `new`, or none when empty.
  String _contact = '';

  @override
  void dispose() {
    _text.dispose();
    _typed.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final t = context.t;
    final file = await chooseFile(t.documents, const ['xml', 'pdf', 'jpg', 'jpeg', 'png', 'heic'], images: true);
    if (file == null || !mounted) return;
    final state = AppScope.read(context);
    ReadDocument? read;
    var accounts = const <AccountView>[];
    final ok = await act(context, () async {
      read = await state.api!.readDocument(
        books: state.books!,
        name: file.name,
        side: _side,
        payment: _payment,
        file: file.bytes,
      );
      if (read!.reading != null) accounts = await state.api!.accounts(books: state.books!, lang: state.lang);
    });
    if (!ok || !mounted) return;
    setState(() {
      _read = read;
      // A receipt was paid the day it was written; when an invoice was, a person says.
      _date = read!.reading == null ? today() : read!.document.date;
      _accounts = accounts;
      _account = read!.reading == null ? '' : read!.proposal?.postings.firstOrNull?.number ?? '';
      _contact = read!.contacts.firstOrNull?.party ?? (read!.newContact == null ? '' : 'new');
      _text.text = read!.proposal?.text ?? read!.document.name ?? '';
    });
  }

  Future<void> _record(bool book) async {
    final read = _read;
    if (read == null) return;
    final state = AppScope.read(context);
    final t = context.t;
    final body = Record(
      book: book,
      date: _date,
      text: _text.text.trim(),
      contact: read.newContact == null ? null : _contact,
      account: book && read.reading != null ? _account : null,
    );
    final ok = await act(
      context,
      () => state.api!.record(books: state.books!, pending: read.pending, body: body),
      done: book ? t.booked : t.filed,
    );
    if (ok) setState(() => _read = null);
  }

  /// What a contact was found by.
  String _by(String by) => switch (by) {
    'vat_id' => context.t.byVatId,
    'tax_number' => context.t.byTaxNumber,
    'bank_account' => context.t.byBankAccount,
    _ => context.t.byName,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final state = AppScope.of(context);
    final read = _read;
    return PageFrame(
      title: t.documents,
      children: [
        Panel(
          child: FormColumn(
            children: [
              Muted(t.documentHint),
              Fields(
                children: [
                  Choice(
                    label: t.direction,
                    value: _side,
                    options: {'purchase': t.purchase, 'sale': t.sale},
                    onChanged: (value) => setState(() => _side = value),
                  ),
                  Choice(
                    label: t.payment,
                    value: _payment,
                    options: {'bank': t.bank, 'cash': t.cash},
                    onChanged: (value) => setState(() => _payment = value),
                  ),
                ],
              ),
              ButtonRow([KButton(label: t.readDocument, icon: KIcons.upload, onPressed: _choose, tone: KTone.primary)]),
            ],
          ),
        ),
        if (read != null) ...[
          const SizedBox(height: 16),
          Panel(
            child: FormColumn(
              children: [
                Text(read.document.number ?? read.document.name ?? read.document.id, style: headingStyle(context)),
                if (read.notAnInvoice case final why?) Failure('${t.notAnInvoice}: $why'),
                if (read.newContact case final fresh?)
                  Choice(
                    label: t.documentContact,
                    value: _contact,
                    options: {
                      for (final found in read.contacts) found.party: '${found.name} (${_by(found.by)})',
                      'new': '${fresh.name} – ${t.keepNewContact}',
                      '': t.noContact,
                    },
                    onChanged: (value) => setState(() => _contact = value),
                  ),
                if (read.proposal case final proposal?) ...[
                  if (read.reading case final reading?)
                    Text(reading.vatRead ? t.checkReading : '${t.checkReading} ${t.vatNotRead}'),
                  DateField(label: t.date, value: _date, onChanged: (value) => _date = value),
                  KTextField(controller: _text, label: t.text),
                  if (read.reading != null)
                    AccountPicker(
                      key: ValueKey(read.pending),
                      accounts: _accounts,
                      label: t.account,
                      value: _account,
                      onChanged: (value) => setState(() => _account = value),
                    ),
                  Postings(proposal.postings),
                  ButtonRow([
                    KButton(label: t.fileAndBook, onPressed: () => _record(true), tone: KTone.primary),
                    KButton(label: t.fileOnly, onPressed: () => _record(false)),
                  ]),
                ] else ...[
                  Muted(t.noProposal),
                  ButtonRow([
                    KButton(label: t.fileOnly, onPressed: () => _record(false), tone: KTone.primary),
                    KButton(label: t.book, onPressed: () => state.go(Screen.book)),
                  ]),
                ],
              ],
            ),
          ),
        ],
        Heading(t.recorded),
        FormColumn(
          children: [
            KTextField(
              controller: _typed,
              label: t.searchDocuments,
              icon: KIcons.search,
              onSubmitted: (value) => setState(() => _search = value.trim()),
              onChanged: (value) {
                if (value.isEmpty && _search.isNotEmpty) setState(() => _search = '');
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Loaded<List<DocumentView>>(
          reload: [_search],
          load: (api, books, state) => api.documents(books: books, search: _search.isEmpty ? null : _search),
          builder: (context, documents) => documents.isEmpty
              ? Muted(_search.isEmpty ? t.noDocuments : t.nothingFound)
              : ListCard(
                  child: Column(
                    children: [
                      for (final document in documents)
                        KListRow(
                          leading: SizedBox(width: 92, child: Text(date(document.date, state.lang))),
                          title: Text(document.number ?? document.name ?? document.id),
                          subtitle: Text(
                            [
                              ?document.partyName,
                              document.format ?? document.mediaType,
                              if (!document.booked) t.notBooked,
                              if (document.keepUntil case final day?) t.keepUntil(date(day, state.lang)),
                            ].join(' · '),
                            style: TextStyle(color: context.k.muted),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (document.due case final due?) Money(due.value),
                              KIconButton(
                                icon: KIcons.download,
                                tooltip: t.original,
                                onPressed: () => saveFile(
                                  context,
                                  document.name ?? document.id,
                                  () => state.api!.original(books: state.books!, document: document.id),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
