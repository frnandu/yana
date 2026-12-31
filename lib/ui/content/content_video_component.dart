import 'dart:async';
import 'dart:io';

import 'package:flick_video_player/flick_video_player.dart';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:yana/models/video_autoplay_preference.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../main.dart';
import '../../utils/base.dart';

class ContentVideoComponent extends StatefulWidget {
  final String url;

  const ContentVideoComponent({super.key, required this.url});

  @override
  State<StatefulWidget> createState() {
    return _ContentVideoComponent();
  }
}

class _ContentVideoComponent extends State<ContentVideoComponent> {
  /// Created on tap, or for autoplay once the video has stayed visible for
  /// [_autoplayDelay]: creating a native player (and starting its download)
  /// for every video note that scrolled by stalled the feed.
  FlickManager? _flickManager;

  bool disposed = false;
  bool visible = false;
  List<ConnectivityResult>? cachedConnectivityResults;
  int lastConnectivityCheck = 0;
  Timer? _autoplayTimer;
  final Key _visibilityKey = UniqueKey();

  static const Duration _autoplayDelay = Duration(milliseconds: 600);

  var userAgent = "Yana/${packageInfo.version}";

  void _start({required bool play}) {
    if (disposed || _flickManager != null) return;
    final VideoPlayerController controller;
    if (widget.url.startsWith("http")) {
      controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.url),
        httpHeaders: {"user-agent": userAgent},
      );
    } else {
      controller = VideoPlayerController.file(File(widget.url));
    }
    setState(() {
      _flickManager = FlickManager(
        autoPlay: play,
        videoPlayerController: controller,
      );
      _flickManager!.flickControlManager!.mute();
    });
  }

  @override
  void dispose() {
    disposed = true;
    _autoplayTimer?.cancel();
    _flickManager?.dispose();
    super.dispose();
  }

  void _handleVisibilityChanged(VisibilityInfo info) {
    if (disposed) return;
    final visibleFraction = info.visibleFraction;

    if (visibleFraction < 0.1) {
      visible = false;
      _autoplayTimer?.cancel();
      _autoplayTimer = null;
      final manager = _flickManager;
      if (manager != null && manager.flickVideoManager!.isPlaying) {
        manager.flickControlManager!.pause();
      }
      return;
    }

    visible = true;
    if (_flickManager == null && visibleFraction >= 0.6 &&
        _autoplayTimer == null) {
      // start only once the user stopped on it, not while flinging past
      _autoplayTimer = Timer(_autoplayDelay, () async {
        _autoplayTimer = null;
        if (disposed || !visible) return;
        if (await shouldAutoPlay()) {
          _start(play: true);
        }
      });
    }
  }

  Future<bool> shouldAutoPlay() async {
    if (cachedConnectivityResults==null || lastConnectivityCheck < DateTime.now().millisecondsSinceEpoch - 10000) {
      lastConnectivityCheck = DateTime.now().millisecondsSinceEpoch;
      cachedConnectivityResults =
        await (Connectivity().checkConnectivity());
    }

    bool hasAnyConnection =
        !cachedConnectivityResults!.contains(ConnectivityResult.none);

    if (hasAnyConnection) {
      VideoAutoplayPreference preference =
          settingProvider.videoAutoplayPreference;
      if (preference == VideoAutoplayPreference.always) {
        return true;
      } else if (preference == VideoAutoplayPreference.wifiOnly) {
        return cachedConnectivityResults!.contains(ConnectivityResult.wifi);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final manager = _flickManager;
    return VisibilityDetector(
      key: _visibilityKey,
      onVisibilityChanged: _handleVisibilityChanged,
      child: Container(
        margin: const EdgeInsets.only(
          top: Base.BASE_PADDING_HALF,
          bottom: Base.BASE_PADDING_HALF,
        ),
        child: manager != null
            ? Center(
                child: FlickVideoPlayer(
                  flickManager: manager,
                  flickVideoWithControls: const FlickVideoWithControls(
                    controls: FlickPortraitControls(
                      iconSize: 32,
                      fontSize: 14,
                    ),
                  ),
                ),
              )
            : GestureDetector(
                onTap: () => _start(play: true),
                child: const AspectRatio(
                  aspectRatio: 16 / 9,
                  child: ColoredBox(
                    color: Colors.black,
                    child: Center(
                      child: Icon(Icons.play_circle_outline,
                          color: Colors.white70, size: 56),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

// The rest of your code (ControlsOverlay class) remains unchanged
// class ControlsOverlay extends StatefulWidget {
//   final VideoPlayerController controller;
//
//   ControlsOverlay({super.key, required this.controller});
//
//   @override
//   State<StatefulWidget> createState() {
//     return _ControlsOverlay();
//   }
// }
//
// class _ControlsOverlay extends State<ControlsOverlay> {
//   late VideoPlayerController controller;
//
//   static const List<Duration> _exampleCaptionOffsets = <Duration>[
//     Duration(seconds: -10),
//     Duration(seconds: -3),
//     Duration(seconds: -1, milliseconds: -500),
//     Duration(milliseconds: -250),
//     Duration.zero,
//     Duration(milliseconds: 250),
//     Duration(seconds: 1, milliseconds: 500),
//     Duration(seconds: 3),
//     Duration(seconds: 10),
//   ];
//   static const List<double> _examplePlaybackRates = <double>[
//     0.25,
//     0.5,
//     1.0,
//     1.5,
//     2.0,
//     3.0,
//     5.0,
//     10.0,
//   ];
//
//   @override
//   void initState() {
//     super.initState();
//     controller = widget.controller;
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Stack(
//       children: <Widget>[
//         AnimatedSwitcher(
//           duration: const Duration(milliseconds: 50),
//           reverseDuration: const Duration(milliseconds: 200),
//           child: controller.value.isPlaying
//               ? const SizedBox.shrink()
//               : Container(
//             color: Colors.black26,
//             child: const Center(
//               child: Icon(
//                 Icons.play_arrow,
//                 color: Colors.white,
//                 size: 100.0,
//                 semanticLabel: 'Play',
//               ),
//             ),
//           ),
//         ),
//         GestureDetector(
//           onTap: () {
//             controller.value.isPlaying ? controller.pause() : controller.play();
//             setState(() {});
//           },
//         ),
//         Align(
//           alignment: Alignment.topLeft,
//           child: PopupMenuButton<Duration>(
//             initialValue: controller.value.captionOffset,
//             tooltip: 'Caption Offset',
//             onSelected: (Duration delay) {
//               controller.setCaptionOffset(delay);
//             },
//             itemBuilder: (BuildContext context) {
//               return <PopupMenuItem<Duration>>[
//                 for (final Duration offsetDuration in _exampleCaptionOffsets)
//                   PopupMenuItem<Duration>(
//                     value: offsetDuration,
//                     child: Text('${offsetDuration.inMilliseconds}ms'),
//                   )
//               ];
//             },
//             child: Padding(
//               padding: const EdgeInsets.symmetric(
//                 vertical: 12,
//                 horizontal: 16,
//               ),
//               child: Text('${controller.value.captionOffset.inMilliseconds}ms'),
//             ),
//           ),
//         ),
//         Align(
//           alignment: Alignment.topRight,
//           child: PopupMenuButton<double>(
//             initialValue: controller.value.playbackSpeed,
//             tooltip: 'Playback speed',
//             onSelected: (double speed) {
//               controller.setPlaybackSpeed(speed);
//             },
//             itemBuilder: (BuildContext context) {
//               return <PopupMenuItem<double>>[
//                 for (final double speed in _examplePlaybackRates)
//                   PopupMenuItem<double>(
//                     value: speed,
//                     child: Text('${speed}x'),
//                   )
//               ];
//             },
//             child: Padding(
//               padding: const EdgeInsets.symmetric(
//                 vertical: 12,
//                 horizontal: 16,
//               ),
//               child: Text('${controller.value.playbackSpeed}x'),
//             ),
//           ),
//         ),
//       ],
//     );
//   }
// }
