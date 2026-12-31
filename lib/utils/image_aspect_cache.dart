import 'dart:collection';

/// Width / height of images by URL, known before they load so that their box
/// has its final size from the first frame.
///
/// An image box that grows when its image arrives pushes everything below it
/// (and, in a list, shifts notes laid out above the viewport): seen as notes
/// jumping and images shaking while scrolling.
class ImageAspectCache {
  static const int _maxEntries = 3000;
  static final LinkedHashMap<String, double> _aspects =
      LinkedHashMap<String, double>();

  static double? get(String url) => _aspects[url];

  static void put(String url, double aspect) {
    if (!aspect.isFinite || aspect <= 0) return;
    _aspects.remove(url);
    _aspects[url] = aspect;
    if (_aspects.length > _maxEntries) {
      _aspects.remove(_aspects.keys.first);
    }
  }

  /// Reads NIP-92 `imeta` tags: `["imeta", "url <url>", "dim <w>x<h>", ...]`.
  static void putFromTags(List<List<String>> tags) {
    for (final tag in tags) {
      if (tag.isEmpty || tag[0] != 'imeta') continue;
      String? url;
      double? aspect;
      for (final entry in tag.skip(1)) {
        if (entry.startsWith('url ')) {
          url = entry.substring(4).trim();
        } else if (entry.startsWith('dim ')) {
          final dim = entry.substring(4).trim().split('x');
          if (dim.length == 2) {
            final w = double.tryParse(dim[0]);
            final h = double.tryParse(dim[1]);
            if (w != null && h != null && w > 0 && h > 0) aspect = w / h;
          }
        }
      }
      if (url != null && aspect != null && !_aspects.containsKey(url)) {
        put(url, aspect);
      }
    }
  }
}
