// SPDX-License-Identifier: MIT
// Documents: a file read in – an e-invoice with its booking proposal, anything else filed to book by hand – and the
// documents recorded, each with its original.

import 'package:kernoid_ui/ui.dart';

import '../api/api.g.dart';
import '../app/format.dart';
import '../app/state.dart';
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

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final t = context.t;
    final file = await chooseFile(t.documents, const ['xml', 'pdf', 'jpg', 'jpeg', 'png', 'heic'], images: true);
    if (file == null || !mounted) return;
    final state = AppScope.read(context);
    ReadDocument? read;
    final ok = await act(context, () async {
      read = await state.api!.readDocument(
        books: state.books!,
        name: file.name,
        side: _side,
        payment: _payment,
        file: file.bytes,
      );
    });
    if (!ok || !mounted) return;
    setState(() {
      _read = read;
      _date = today();
      _text.text = read!.proposal?.text ?? read!.document.name ?? '';
    });
  }

  Future<void> _record(bool book) async {
    final read = _read;
    if (read == null) return;
    final state = AppScope.read(context);
    final t = context.t;
    final body = Record(book: book, date: _date, text: _text.text.trim());
    final ok = await act(
      context,
      () => state.api!.record(books: state.books!, pending: read.pending, body: body),
      done: book ? t.booked : t.filed,
    );
    if (ok) setState(() => _read = null);
  }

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
                if (read.proposal case final proposal?) ...[
                  DateField(label: t.date, value: _date, onChanged: (value) => _date = value),
                  KTextField(controller: _text, label: t.text),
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
        Loaded<List<DocumentView>>(
          load: (api, books, state) => api.documents(books: books),
          builder: (context, documents) => documents.isEmpty
              ? Muted(t.noDocuments)
              : ListCard(
                  child: Column(
                    children: [
                      for (final document in documents)
                        KListRow(
                          leading: SizedBox(width: 92, child: Text(date(document.date, state.lang))),
                          title: Text(document.number ?? document.name ?? document.id),
                          subtitle: Text(
                            '${document.format ?? document.mediaType}${document.booked ? '' : ' · ${t.notBooked}'}',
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
