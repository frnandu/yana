import 'package:flutter/widgets.dart';

/// Keeps the item widget of each event of a feed between builds.
///
/// Flutter skips rebuilding an element whose widget is the same instance,
/// so when a feed rebuilds only because events were added, the notes already
/// on screen are not built again (content parsing, layout, images).
/// Any other rebuild (settings, filters, theme...) drops the cache.
class EventWidgetCache {
  final Map<String, Widget> _widgets = {};

  bool _onlyEventsChanged = false;

  /// Call before the rebuild that new or removed events cause.
  void markEventsChanged() {
    _onlyEventsChanged = true;
  }

  /// Call at the start of the feed's build.
  void beginBuild() {
    if (!_onlyEventsChanged) {
      _widgets.clear();
    }
    _onlyEventsChanged = false;
  }

  Widget get(String key, Widget Function() create) =>
      _widgets[key] ??= create();
}
