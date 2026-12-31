import 'package:flutter/widgets.dart';

/// The few Material Symbols the app uses, from the variable Outlined font in
/// assets/fonts (Apache 2.0, from google/material-design-icons). It supports the
/// `fill` and `weight` axes of [Icon].
///
/// Replaces package:material_symbols_icons, whose ~44MB of generated Dart (all
/// symbols, three styles) went into every debug build. Add new icons here with
/// their codepoint from https://fonts.google.com/icons.
abstract final class Symbols {
  static const String _family = 'MaterialSymbolsOutlined';

  static const IconData account_balance_wallet =
      IconData(0xe850, fontFamily: _family);
  static const IconData bolt = IconData(0xea0b, fontFamily: _family);
  static const IconData edit_square = IconData(0xf88d, fontFamily: _family);
  static const IconData favorite = IconData(0xe87e, fontFamily: _family);
  static const IconData home = IconData(0xe9b2, fontFamily: _family);

  /// Same glyph as [home]; filled through `Icon(fill: 1)`.
  static const IconData home_filled = home;
  static const IconData mail = IconData(0xe159, fontFamily: _family);
  static const IconData mode_comment_rounded =
      IconData(0xe253, fontFamily: _family);
  static const IconData more_horiz = IconData(0xe5d3, fontFamily: _family);
  static const IconData more_vert_sharp = IconData(0xe5d4, fontFamily: _family);
  static const IconData notifications = IconData(0xe7f5, fontFamily: _family);
  static const IconData qr_code = IconData(0xef6b, fontFamily: _family);
  static const IconData repeat = IconData(0xe040, fontFamily: _family);
  static const IconData search = IconData(0xef7a, fontFamily: _family);
}
