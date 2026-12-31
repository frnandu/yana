import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../main.dart';
import '../utils/link_meta.dart';

/// Link preview metadata by URL, fetched off the UI isolate.
class LinkPreviewDataProvider extends ChangeNotifier {
  static const int CACHE_LENGTH = 300;

  /// Pages fetched at the same time; the rest wait.
  static const int _maxConcurrent = 3;

  /// URL -> metadata, null when the page has none or failed. LRU.
  final LinkedHashMap<String, LinkMeta?> _data = LinkedHashMap();

  final Set<String> _requested = {};
  final ListQueue<String> _queue = ListQueue();
  int _running = 0;
  Timer? _notifyTimer;

  bool isLoaded(String link) => _data.containsKey(link);

  LinkMeta? getPreviewData(String link) => _data[link];

  /// Starts fetching [link] unless it is fetched or queued already.
  void load(String link) {
    if (_data.containsKey(link) || !_requested.add(link)) {
      return;
    }
    _queue.add(link);
    _pump();
  }

  void _pump() {
    while (_running < _maxConcurrent && _queue.isNotEmpty) {
      final link = _queue.removeFirst();
      _running++;
      fetchLinkMeta(link, userAgent: "Yana/${packageInfo.version}")
          .catchError((_) => null)
          .then((meta) {
        _running--;
        _requested.remove(link);
        _data.remove(link);
        _data[link] = meta;
        if (_data.length > CACHE_LENGTH) {
          _data.remove(_data.keys.first);
        }
        _scheduleNotify();
        _pump();
      });
    }
  }

  void _scheduleNotify() {
    _notifyTimer ??= Timer(const Duration(milliseconds: 100), () {
      _notifyTimer = null;
      notifyListeners();
    });
  }

  void clear() {
    _data.clear();
  }
}
