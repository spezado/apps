// SPDX-License-Identifier: MIT
// The first start on the desktop: install spezado on this device – downloaded, checked, started with its icon in the
// menu bar, paired at once – or connect to a spezado that runs already.

import 'package:kernoid_ui/ui.dart';

import '../app/state.dart';
import '../install/installer.dart';
import '../widgets/common.dart';
import 'pair.dart';

class WelcomePage extends StatefulWidget {
  const WelcomePage({super.key});

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  bool _connect = false;
  bool _atLogin = true;
  double? _progress;
  String? _failure;

  Future<void> _install() async {
    final state = AppScope.read(context);
    final t = context.t;
    setState(() {
      _progress = 0;
      _failure = null;
    });
    try {
      await state.installAndPair(
        atLogin: _atLogin,
        progress: (share) {
          if (mounted) setState(() => _progress = share);
        },
      );
    } on InstallException catch (error) {
      if (!mounted) return;
      setState(() {
        _progress = null;
        _failure = switch (error) {
          KeychainException() => keychainText(t, error),
          InstallException(message: 'running') => t.alreadyRunning,
          _ => t.installFailed(error.message),
        };
        if (error.message == 'running') _connect = true;
      });
    } on Exception catch (error) {
      // Nothing else is expected; it must not leave the page waiting.
      if (!mounted) return;
      setState(() {
        _progress = null;
        _failure = t.installFailed('$error');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final t = context.t;
    if (_connect || !state.canInstall) {
      return Column(
        children: [
          if (_failure case final failure?)
            ColoredBox(
              color: context.k.bg,
              child: Padding(padding: const EdgeInsets.all(16), child: Failure(failure)),
            ),
          Expanded(
            child: PairPage(
              onBack: state.canInstall
                  ? () => setState(() {
                      _connect = false;
                      _failure = null;
                    })
                  : null,
            ),
          ),
        ],
      );
    }
    final busy = _progress != null;
    return KScaffold(
      background: context.k.bg,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: FormColumn(
              children: [
                Align(alignment: Alignment.centerLeft, child: const KBrandMark(size: 56)),
                const SizedBox(height: 8),
                Text(t.welcomeTitle, style: titleStyle(context)),
                Muted(t.welcomeText),
                Panel(
                  child: FormColumn(
                    children: [
                      Text(t.installTitle, style: headingStyle(context)),
                      Muted(
                        Installer.hasTray
                            ? t.installText(state.installer.version)
                            : t.installTextNoTray(state.installer.version),
                      ),
                      KToggleRow(
                        checkbox: true,
                        title: Text(t.startAtLogin),
                        value: _atLogin,
                        onChanged: busy ? null : (value) => setState(() => _atLogin = value),
                      ),
                      if (busy) KProgressBar(value: _progress! > 0 && _progress! < 1 ? _progress : null),
                      if (state.keychain case final keychain? when busy) Muted(keychainText(t, keychain)),
                      if (_failure case final failure?) Failure(failure),
                      ButtonRow([
                        KButton(label: t.installAndStart, onPressed: busy ? null : _install, tone: KTone.primary),
                      ]),
                    ],
                  ),
                ),
                KButton(
                  label: t.connectInstead,
                  onPressed: busy ? null : () => setState(() => _connect = true),
                  tone: KTone.quiet,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
