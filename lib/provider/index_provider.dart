import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../config/app_features.dart';
import '../utils/index_taps.dart';

class IndexProvider extends ChangeNotifier {
  int _currentTap = 0;

  int get currentTap => _currentTap;

  IndexProvider({int? indexTap}) {
    if (indexTap != null) {
      _currentTap = indexTap;
    }
  }

  void setCurrentTap(int v) {
    if (!AppFeatures.enableSearch && v == IndexTaps.SEARCH) {
      return;
    }
    if (!AppFeatures.enableDm && v == IndexTaps.DM) {
      return;
    }
    _currentTap = v;
    notifyListeners();
  }

  TabController? _followTabController;

  void setFollowTabController(TabController? followTabController) {
    _followTabController = followTabController;
  }

  ScrollController? _followPostsScrollController;

  void setFollowPostsScrollController(
    ScrollController? followPostsScrollController,
  ) {
    _followPostsScrollController = followPostsScrollController;
    _bindScrollDirection(followPostsScrollController);
  }

  ScrollController? _followScrollController;

  void setFollowScrollController(ScrollController? followScrollController) {
    _followScrollController = followScrollController;
    _bindScrollDirection(followScrollController);
  }

  /// The notifications list: only its scroll direction is followed, to hide
  /// the bars while scrolling down.
  void setMentionedScrollController(
    ScrollController? mentionedScrollController,
  ) {
    _bindScrollDirection(mentionedScrollController);
  }

  void followScrollToTop() {
    if (_followTabController != null) {
      if (_followTabController!.index == 0 &&
          _followPostsScrollController != null) {
        _followPostsScrollController!.animateTo(
          0,
          curve: Curves.ease,
          duration: const Duration(seconds: 1),
        );
      } else if (_followTabController!.index == 1 &&
          _followScrollController != null) {
        _followScrollController!.animateTo(
          0,
          curve: Curves.ease,
          duration: const Duration(seconds: 1),
        );
      }
    }
  }

  ScrollController? get followScrollController => _followScrollController;

  ScrollDirectionCallback? scrollCallback;

  /// Controllers that already report their scroll direction. The setters are
  /// called from build methods: without this every rebuild added one more
  /// listener, so each scroll frame ran the callback more and more times.
  static final Expando<bool> _boundControllers = Expando();

  void _bindScrollDirection(ScrollController? controller) {
    if (controller == null || _boundControllers[controller] == true) {
      return;
    }
    _boundControllers[controller] = true;
    controller.addListener(() {
      if (controller.hasClients) {
        scrollCallback?.call(controller.position.userScrollDirection);
      }
    });
  }

  void addScrollListener(ScrollDirectionCallback listener) {
    scrollCallback = listener;
  }
}

typedef ScrollDirectionCallback = void Function(ScrollDirection direction);
