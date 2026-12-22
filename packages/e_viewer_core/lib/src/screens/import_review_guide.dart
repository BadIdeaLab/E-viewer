import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../series/import_plan.dart';

/// Tracks only the next decision. A target may be offscreen, inside a
/// collapsed group, or replaced entirely by a new decision after an edit.
class ImportReviewGuide {
  final header = GlobalKey();
  final scroll = ScrollController();
  final _rows = <String, GlobalKey>{};
  final _expansions = <String, ExpansibleController>{};
  final _focus = FocusNode();
  final _highlight = ValueNotifier(false);
  Timer? _timer;
  int _request = 0;
  ReviewTarget? _target;

  void update(ReviewTarget? target) {
    if (_target == target) return;
    _request++;
    _target = target;
    _timer?.cancel();
    _highlight.value = false;
  }

  GlobalKey rowKey(ImportGroup group) =>
      _rows.putIfAbsent(group.identity, () => GlobalKey());

  ExpansibleController expansion(ImportGroup group) =>
      _expansions.putIfAbsent(group.identity, ExpansibleController.new);

  Widget action(
    ImportGroup group,
    ReviewStep step,
    Widget Function(FocusNode?) build, {
    String? itemId,
  }) {
    if (_target != (groupId: group.identity, step: step, itemId: itemId)) {
      return build(null);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: _highlight,
      child: build(_focus),
      builder: (context, active, child) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: active
              ? Theme.of(context).colorScheme.tertiaryContainer
              : null,
          border: Border.all(
            width: 2,
            color: active
                ? Theme.of(context).colorScheme.tertiary
                : Colors.transparent,
          ),
        ),
        child: child,
      ),
    );
  }

  Future<void> reveal(ImportPlan plan) async {
    final target = _target;
    if (target == null || !scroll.hasClients) return;
    final request = ++_request;
    final frame = WidgetsBinding.instance;
    FocusManager.instance.primaryFocus?.unfocus();

    // Move by measured viewports, not assumed item heights. A jump may change
    // the estimated end of a lazily laid out list; read it again each frame.
    while (_rows[target.groupId]?.currentContext == null) {
      final position = scroll.position;
      final forward =
          header.currentContext != null ||
          plan.groups
              .takeWhile((group) => group.identity != target.groupId)
              .any((group) => _rows[group.identity]?.currentContext != null);
      final delta = position.viewportDimension;
      final offset = (position.pixels + (forward ? delta : -delta)).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (offset == position.pixels) return;
      scroll.jumpTo(offset.toDouble());
      await frame.endOfFrame;
      if (_request != request || !scroll.hasClients) return;
    }

    _expansions[target.groupId]?.expand();
    await frame.endOfFrame;
    if (_request != request) return;
    final context = _focus.context;
    if (context == null || !context.mounted) return;
    await Scrollable.ensureVisible(context, alignment: 0.35);
    await frame.endOfFrame;
    if (_request != request || !context.mounted) return;
    _focus.requestFocus();
    context.findRenderObject()?.sendSemanticsEvent(const FocusSemanticEvent());
    _timer?.cancel();
    _highlight.value = true;
    _timer = Timer(
      const Duration(milliseconds: 1400),
      () => _highlight.value = false,
    );
  }

  void dispose() {
    _request++;
    _timer?.cancel();
    _highlight.dispose();
    _focus.dispose();
    scroll.dispose();
    for (final controller in _expansions.values) {
      controller.dispose();
    }
  }
}
