// SPDX-License-Identifier: MIT
// The spezado paired with is too old for this app: one the app installed is replaced by the version it comes with, on
// the same books; any other is for the person to update.

import 'dart:io';

import 'package:kernoid_ui/ui.dart';

import '../app/state.dart';
import '../install/installer.dart';
import '../widgets/common.dart';

class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key});

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  bool _atLogin = true;
  double? _progress;
  String? _failure;

  Future<void> _update() async {
    final state = AppScope.read(context);
    final t = context.t;
    setState(() {
      _progress = 0;
      _failure = null;
    });
    try {
      await state.update(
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
          InstallException(message: 'running') => t.quitFirst,
          _ => t.installFailed(error.message),
        };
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
    final version = state.outdated ?? '';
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
                Text(t.updateTitle, style: titleStyle(context)),
                if (version.isNotEmpty) Muted(t.updateFound(version, state.address.toString())),
                if (!state.canUpdate) Muted(t.updateElsewhere(oldestSpezado)),
                if (state.canUpdate)
                  Panel(
                    child: FormColumn(
                      children: [
                        Muted(t.updateText(state.installer.version)),
                        Muted(t.updateBooks),
                        if (Platform.isMacOS) Muted(t.keychainAhead),
                        KToggleRow(
                          checkbox: true,
                          title: Text(t.startAtLogin),
                          value: _atLogin,
                          onChanged: busy ? null : (value) => setState(() => _atLogin = value),
                        ),
                        if (busy) KProgressBar(value: _progress! > 0 && _progress! < 1 ? _progress : null),
                        if (state.keychain case final keychain? when busy) Muted(keychainText(t, keychain)),
                        if (_failure case final failure?) Failure(failure),
                        ButtonRow([KButton(label: t.update, onPressed: busy ? null : _update, tone: KTone.primary)]),
                      ],
                    ),
                  ),
                ButtonRow([
                  KButton(label: t.tryAgain, onPressed: busy ? null : state.check, tone: KTone.quiet),
                  KButton(label: t.pairAgain, onPressed: busy ? null : state.unpair, tone: KTone.quiet),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
