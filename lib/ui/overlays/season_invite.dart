import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swiftie_quiz/state/season_invite_controller.dart';
import 'package:swiftie_quiz/ui/overlays/toast_host.dart';
import 'package:swiftie_quiz/ui/theme/app_motion.dart';

class SeasonInvite extends ConsumerStatefulWidget {
  const SeasonInvite({super.key});

  static const String title = "It's the winter season";
  static const String sub = 'Click here to turn on the snow';

  @override
  ConsumerState<SeasonInvite> createState() => _SeasonInviteState();
}

class _SeasonInviteState extends ConsumerState<SeasonInvite> {
  final Object _slot = Object();
  late final ToastStack _stack;
  bool _shown = false;
  bool _leaving = false;
  bool _reduced = false;
  Timer? _removal;

  @override
  void initState() {
    super.initState();
    _stack = ref.read(toastStackProvider.notifier);
    final stack = _stack;
    final slot = _slot;
    _shown = ref.read(seasonInviteProvider);
    if (_shown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _shown) {
          stack.add(slot);
        }
      });
    }
    ref.listenManual(seasonInviteProvider, (_, due) => _sync(due));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = AppMotion.reduced(context);
  }

  @override
  void dispose() {
    _removal?.cancel();
    final stack = _stack;
    final slot = _slot;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => stack.remove(slot))
      ..ensureVisualUpdate();
    super.dispose();
  }

  void _sync(bool due) {
    if (due) {
      _removal?.cancel();
      _removal = null;
      _stack.add(_slot);
      setState(() {
        _shown = true;
        _leaving = false;
      });
      return;
    }
    if (!_shown || _leaving) {
      return;
    }
    if (_reduced) {
      _remove();
      return;
    }
    setState(() => _leaving = true);
    _removal = Timer(ToastMotion.fade, _remove);
  }

  void _remove() {
    _removal = null;
    _stack.remove(_slot);
    setState(() {
      _shown = false;
      _leaving = false;
    });
  }

  void _accept() => ref.read(seasonInviteProvider.notifier).accept();

  void _close() => ref.read(seasonInviteProvider.notifier).close();

  @override
  Widget build(BuildContext context) {
    if (!_shown) {
      return const SizedBox.shrink();
    }
    final order = ref.watch(toastStackProvider);
    return Stack(
      children: [
        ToastSlot(
          index: order.indexOf(_slot),
          child: ToastMotion(
            shown: !_leaving,
            child: ToastCard(
              title: SeasonInvite.title,
              sub: SeasonInvite.sub,
              onTap: _accept,
              onDismiss: _close,
            ),
          ),
        ),
      ],
    );
  }
}
