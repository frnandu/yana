import 'package:flutter/material.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart' show LinkPreviewData;
import 'package:yana/utils/string_util.dart';

class LinkPreviewDataProvider extends ChangeNotifier {
  static const CACHE_LENGTH = 100;

  Map<String, LinkPreviewData> _data = {};

  int _index = 0;

  List<String?> _cacheKey = List.filled(CACHE_LENGTH, null);

  void set(String link, LinkPreviewData? data) {
    if (data != null) {
      // remove cache
      var cachedLink = _cacheKey[_index];
      if (StringUtil.isNotBlank(cachedLink)) {
        _data.remove(cachedLink);
      }

      // save new cache
      _data[link] = data;
      _cacheKey[_index] = link;

      // index move to next
      _index++;
      _index %= CACHE_LENGTH;

      notifyListeners();
    }
  }

  LinkPreviewData? getPreviewData(String link) {
    return _data[link];
  }

  void clear() {
    _data.clear();
  }
}
