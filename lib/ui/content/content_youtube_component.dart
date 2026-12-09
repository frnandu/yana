import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:yana/utils/string_util.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

import 'content_link_pre_component.dart';

class ContentYoutubeComponent extends StatefulWidget {
  final String link;

  const ContentYoutubeComponent({
    super.key,
    required this.link,
  });

  @override
  State<ContentYoutubeComponent> createState() =>
      _ContentYoutubeComponentState();
}

class _ContentYoutubeComponentState extends State<ContentYoutubeComponent> {
  YoutubePlayerController? _controller;

  /// youtube_player_flutter only supports Android, iOS, macOS and web.
  static bool get _playerSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();
    _createController();
  }

  @override
  void didUpdateWidget(covariant ContentYoutubeComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link != widget.link) {
      _controller?.close();
      _controller = null;
      _createController();
    }
  }

  void _createController() {
    if (!_playerSupported) return;
    var videoId = YoutubePlayerController.convertUrlToId(widget.link);
    if (StringUtil.isBlank(videoId)) return;
    _controller = YoutubePlayerController.fromVideoId(
      videoId: videoId!,
      autoPlay: false,
    );
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return ContentLinkPreComponent(
        link: widget.link,
      );
    }
    return YoutubePlayer(controller: controller);
  }
}
