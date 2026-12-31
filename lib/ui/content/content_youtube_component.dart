import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:yana/main.dart';
import 'package:yana/utils/image_decode_size.dart';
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

  /// Video id, when the link is a YouTube video this platform can play.
  String? _videoId;

  /// youtube_player_flutter only supports Android, iOS, macOS and web.
  static bool get _playerSupported =>
      kIsWeb ||
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  @override
  void initState() {
    super.initState();
    _videoId = _parseVideoId();
  }

  @override
  void didUpdateWidget(covariant ContentYoutubeComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link != widget.link) {
      _controller?.close();
      _controller = null;
      _videoId = _parseVideoId();
    }
  }

  String? _parseVideoId() {
    if (!_playerSupported) return null;
    var videoId = YoutubePlayerController.convertUrlToId(widget.link);
    return StringUtil.isBlank(videoId) ? null : videoId;
  }

  /// The player is a WebView: creating one per YouTube link while the feed
  /// scrolls is very expensive, so the feed shows the thumbnail and the
  /// player is created only when the user taps it.
  void _play() {
    setState(() {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: _videoId!,
        autoPlay: true,
      );
    });
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final videoId = _videoId;
    if (videoId == null) {
      return ContentLinkPreComponent(
        link: widget.link,
      );
    }
    final controller = _controller;
    if (controller != null) {
      return YoutubePlayer(controller: controller);
    }
    return GestureDetector(
      onTap: _play,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Colors.black),
            CachedNetworkImage(
              imageUrl: 'https://i.ytimg.com/vi/$videoId/hqdefault.jpg',
              fit: BoxFit.cover,
              memCacheWidth: decodeWidth(context),
              cacheManager: localCacheManager,
              placeholder: (context, url) => const SizedBox.shrink(),
              errorWidget: (context, url, error) => const SizedBox.shrink(),
            ),
            const Center(child: _PlayButton()),
          ],
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        color: Color(0xCC000000),
        shape: BoxShape.circle,
      ),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Icon(Icons.play_arrow, color: Colors.white, size: 40),
      ),
    );
  }
}
