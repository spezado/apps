// SPDX-License-Identifier: MIT
// What devices whose clock was wrong dated more than a day ahead: until that time has come, every page says so.

import 'package:kernoid_ui/ui.dart';

import '../app/format.dart';
import '../app/state.dart';
import 'common.dart';

/// Which device dated how many entries ahead, up to when, and what that means; nothing where none is.
class HeldBackNotice extends StatelessWidget {
  const HeldBackNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final held = state.heldBack;
    if (held.isEmpty) return const SizedBox.shrink();
    final t = context.t;
    final k = context.k;
    return Semantics(
      liveRegion: true,
      container: true,
      child: ConstrainedBox(
        // Many devices, a low window: the page below keeps its room, and the notice scrolls.
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.4),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: k.error, width: 4)),
                  color: k.panel,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.heldBack, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    for (final device in held)
                      Text(switch (device.until) {
                        final until? => t.heldBackUntil(device.name, device.events, date(until, state.lang)),
                        null => t.heldBackNever(device.name, device.events),
                      }),
                    const SizedBox(height: 6),
                    Muted(t.heldBackHelp),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
