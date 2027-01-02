// SPDX-License-Identifier: MIT
// The frame: pairing first, then setting up books, then the pages with their navigation – read again whenever the
// books change.

import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:kernoid_l10n/l10n/app_localizations.dart' as kit;
import 'package:kernoid_ui/ui.dart';

import '../l10n/app_localizations.dart';
import '../pages/accounts.dart';
import '../pages/bank.dart';
import '../pages/book.dart';
import '../pages/closing.dart';
import '../pages/documents.dart';
import '../pages/invoices.dart';
import '../pages/journal.dart';
import '../pages/overview.dart';
import '../pages/welcome.dart';
import '../pages/reports.dart';
import '../pages/review.dart';
import '../pages/set_up.dart';
import '../pages/update.dart';
import '../widgets/common.dart';
import '../widgets/held_back.dart';
import 'state.dart';
import 'theme.dart';

class SpezadoApp extends StatelessWidget {
  const SpezadoApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => KApp(
          onGenerateTitle: (_) => 'spezado',
          mode: state.theme,
          brand: spezadoBrand,
          // The language chosen in the app, not the system's: the only one offered.
          supportedLocales: [Locale(state.lang)],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            kit.AppLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          home: const _Home(),
        ),
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.outdated != null) return const UpdatePage();
    if (!state.paired) return const WelcomePage();
    if (state.allBooks == null) {
      return KScaffold(
        background: context.k.bg,
        body: Center(
          child: state.failure == null && state.keychain == null
              ? const KLoading()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (state.keychain case final keychain?)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Failure(keychainText(context.t, keychain)),
                      )
                    else
                      Failure(context.t.offline(state.address.toString())),
                    const SizedBox(height: 12),
                    ButtonRow([
                      KButton(label: context.t.tryAgain, onPressed: state.check, tone: KTone.primary),
                      KButton(label: context.t.pairAgain, onPressed: state.unpair),
                    ]),
                  ],
                ),
        ),
      );
    }
    if (state.allBooks!.isEmpty) return const SetUpPage();
    return const _Shell();
  }
}

/// The pages in the navigation, with their icons; booking is the button above them.
const _pages = [
  (Screen.overview, KIcons.alignLeft),
  (Screen.journal, KIcons.notebook),
  (Screen.bank, KIcons.inbox),
  (Screen.documents, KIcons.fileText),
  (Screen.invoices, KIcons.send),
  (Screen.accounts, KIcons.folderTree),
  (Screen.reports, KIcons.calendarCheck),
  (Screen.review, KIcons.flag),
  (Screen.closing, KIcons.lock),
];

String pageName(BuildContext context, Screen page) {
  final t = context.t;
  return switch (page) {
    Screen.overview => t.overview,
    Screen.journal => t.journal,
    Screen.bank => t.bank,
    Screen.documents => t.documents,
    Screen.invoices => t.invoices,
    Screen.accounts => t.accounts,
    Screen.reports => t.reports,
    Screen.review => t.review,
    Screen.closing => t.closing,
    Screen.book => t.book,
  };
}

class _Shell extends StatelessWidget {
  const _Shell();

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, room) => _frame(context, wide: room.maxWidth >= 900));

  Widget _frame(BuildContext context, {required bool wide}) {
    final state = AppScope.of(context);
    final page = switch (state.page) {
      Screen.overview => const OverviewPage(),
      Screen.journal => const JournalPage(),
      Screen.bank => const BankPage(),
      Screen.documents => const DocumentsPage(),
      Screen.invoices => const InvoicesPage(),
      Screen.accounts => const AccountsPage(),
      Screen.reports => const ReportsPage(),
      Screen.review => const ReviewPage(),
      Screen.closing => const ClosingPage(),
      Screen.book => const BookPage(),
    };
    final content = Column(
      children: [
        if (state.failure case final failure?) Failure(failure),
        const HeldBackNotice(),
        Expanded(
          child: KeyedSubtree(key: ValueKey(state.page), child: page),
        ),
      ],
    );
    final k = context.k;
    if (!wide) {
      return KScaffold(
        background: k.bg,
        topBar: KTopBar(
          title: pageName(context, state.page),
          leading: KMenuButton<Screen>(
            tooltip: context.t.pages,
            icon: KIcons.list,
            items: () => [
              for (final (page, icon) in _pages)
                KMenuItem(value: page, label: pageName(context, page), icon: icon, checked: page == state.page),
            ],
            onSelected: state.go,
          ),
          actions: const [_Tools()],
        ),
        floating: state.page == Screen.book
            ? null
            : KFloatingButton(icon: KIcons.plus, tooltip: context.t.book, onPressed: () => state.go(Screen.book)),
        body: content,
      );
    }
    return KScaffold(
      background: k.bg,
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(width: KSize.sideWidth, color: k.panel, child: const _Navigation()),
          const KDivider(vertical: true),
          Expanded(
            child: Column(
              children: [
                KTopBar(
                  titleWidget: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      state.current?.ownerName ?? '',
                      style: TextStyle(fontFamily: serif, fontSize: 17, color: k.muted),
                    ),
                  ),
                  actions: const [_Tools()],
                ),
                Expanded(child: content),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Navigation extends StatelessWidget {
  const _Navigation();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 8, 20),
          child: Align(alignment: Alignment.centerLeft, child: KBrandMark(size: 36)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: KButton(
            label: context.t.book,
            icon: KIcons.plus,
            onPressed: () => state.go(Screen.book),
            tone: KTone.primary,
            expand: true,
          ),
        ),
        for (final (page, icon) in _pages)
          KSideItem(
            icon: icon,
            label: pageName(context, page),
            selected: state.page == page,
            onTap: () => state.go(page),
          ),
      ],
    );
  }
}

/// The year, the language and the appearance.
class _Tools extends StatelessWidget {
  const _Tools();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.t;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        KIconButton(tooltip: t.previousYear, icon: KIcons.chevronLeft, onPressed: () => state.setYear(state.year - 1)),
        Text('${state.year}', style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()], fontSize: 16)),
        KIconButton(tooltip: t.nextYear, icon: KIcons.chevronRight, onPressed: () => state.setYear(state.year + 1)),
        KMenuButton<VoidCallback>(
          tooltip: t.settings,
          items: () => [
            KMenuItem(
              value: () => state.setLang(state.lang == 'de' ? 'en' : 'de'),
              label: t.otherLanguage,
              icon: KIcons.languages,
            ),
            for (final (mode, name) in [
              (KThemeMode.system, t.themeAuto),
              (KThemeMode.light, t.themeLight),
              (KThemeMode.dark, t.themeDark),
            ])
              KMenuItem(value: () => state.setTheme(mode), label: name, checked: state.theme == mode),
            KMenuItem(value: state.unpair, label: t.unpair, icon: KIcons.logOut),
          ],
          onSelected: (action) => action(),
        ),
      ],
    );
  }
}
