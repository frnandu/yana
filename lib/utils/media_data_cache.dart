import 'package:flutter/material.dart';

class MediaDataCache {
  late Size size;
  bool init=false;
  late EdgeInsets padding;

  void update(BuildContext context) {
    if (init) {
      return; // No need to update if already set
    }
    // aspect lookups: MediaQuery.of would rebuild the caller on any change
    size = MediaQuery.sizeOf(context);
    padding = MediaQuery.paddingOf(context);
    init = true;
  }
}
