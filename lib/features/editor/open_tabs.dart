import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Geöffnete Notizbücher als Tabs (wie Browser-Tabs) über dem Editor.
class OpenTabs {
  const OpenTabs({this.ids = const [], this.active});
  final List<String> ids;
  final String? active;
}

class OpenTabsNotifier extends Notifier<OpenTabs> {
  static const maxTabs = 8;

  @override
  OpenTabs build() => const OpenTabs();

  /// Öffnet (oder aktiviert) ein Notizbuch als Tab.
  void open(String id) {
    final ids = [...state.ids];
    if (!ids.contains(id)) {
      final at = state.active == null
          ? ids.length
          : ids.indexOf(state.active!) + 1;
      ids.insert(at.clamp(0, ids.length), id);
      while (ids.length > maxTabs) {
        ids.removeAt(ids.first == id ? 1 : 0);
      }
    }
    state = OpenTabs(ids: ids, active: id);
  }

  void activate(String id) {
    if (state.ids.contains(id)) state = OpenTabs(ids: state.ids, active: id);
  }

  /// Schließt einen Tab. Liefert den neuen aktiven Tab (oder null).
  String? close(String id) {
    final ids = [...state.ids];
    final idx = ids.indexOf(id);
    if (idx < 0) return state.active;
    ids.removeAt(idx);
    var active = state.active;
    if (active == id) {
      active = ids.isEmpty ? null : ids[(idx - 1).clamp(0, ids.length - 1)];
    }
    state = OpenTabs(ids: ids, active: active);
    return active;
  }

  void move(int from, int to) {
    final ids = [...state.ids];
    final id = ids.removeAt(from);
    ids.insert(to.clamp(0, ids.length), id);
    state = OpenTabs(ids: ids, active: state.active);
  }
}

final openTabsProvider = NotifierProvider<OpenTabsNotifier, OpenTabs>(
  OpenTabsNotifier.new,
);
