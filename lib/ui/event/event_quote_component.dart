import 'dart:collection';

import 'package:flutter/rendering.dart';
import 'package:ndk_core/domain_layer/entities/nip_01_event.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../i18n/i18n.dart';
import '../../provider/single_event_provider.dart';
import '../../utils/base.dart';
import '../../utils/router_path.dart';
import 'package:go_router/go_router.dart';
import '../cust_state.dart';
import 'event_main_component.dart';

class EventQuoteComponent extends StatefulWidget {
  Nip01Event? event;

  String? id;

  bool showVideo;

  bool showReactions;

  EventQuoteComponent({
    super.key,
    this.event,
    this.id,
    this.showReactions = false,
    this.showVideo = false,
  });

  @override
  State<StatefulWidget> createState() {
    return _EventQuoteComponent();
  }
}

class _EventQuoteComponent extends CustState<EventQuoteComponent> {
  // ScreenshotController screenshotController = ScreenshotController();

  @override
  Widget doBuild(BuildContext context) {

    var themeData = Theme.of(context);
    var cardColor = themeData.cardColor;
    // no blurred shadow: barely visible (5% opacity) but a blur to raster
    // for every quote while scrolling
    var boxDecoration = BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      color: themeData.focusColor,
    );

    if (widget.event != null) {
      return buildEventWidget(widget.event!, cardColor, boxDecoration);
    }

    return Selector<SingleEventProvider, Nip01Event?>(
      builder: (context, event, child) {
        if (event == null) {
          return buildBlankWidget(boxDecoration);
        }

        return buildEventWidget(event, cardColor, boxDecoration);
      },
      selector: (context, _provider) {
        return _provider.getEvent(widget.id!);
      },
    );
  }

  Widget buildEventWidget(
      Nip01Event event, Color cardColor, BoxDecoration boxDecoration) {
    return _RecordHeight(
        id: event.id,
        // Screenshot(
        // controller: screenshotController,
        // child:
        child: Container(
      // padding: const EdgeInsets.only(top: Base.BASE_PADDING),
      margin: const EdgeInsets.only(
          top: Base.BASE_PADDING, bottom: Base.BASE_PADDING),
      decoration: boxDecoration,
      child: GestureDetector(
        onTap: () {
          jumpToThread(event);
        },
        behavior: HitTestBehavior.translucent,
        child: EventMainComponent(
          // screenshotController: screenshotController,
          event: event,
          addDivider: false,
          showReactions: widget.showReactions,
          showReplying: false,
          textOnTap: () {
            jumpToThread(event);
          },
          showVideo: widget.showVideo,
          imageListMode: true,
        ),
      ),
      // ),
    ));
  }

  /// Height of a quote whose note is unknown yet.
  static const double _defaultHeight = 120;

  /// Takes the height the quote had when last shown (or a typical one), so
  /// the note does not jump when the quoted note arrives.
  Widget buildBlankWidget(BoxDecoration boxDecoration) {
    final height = _QuoteHeights.get(widget.id) ?? _defaultHeight;
    return Container(
      margin: const EdgeInsets.only(
          top: Base.BASE_PADDING, bottom: Base.BASE_PADDING),
      height: (height - 2 * Base.BASE_PADDING).clamp(40.0, double.infinity),
      decoration: boxDecoration,
      child: Center(child: Text(I18n.of(context).Note_loading)),
    );
  }

  void jumpToThread(Nip01Event event) {
    context.push(RouterPath.THREAD_DETAIL, extra: event);
  }

  @override
  Future<void> onReady(BuildContext context) async {}
}

/// Laid-out heights of quoted notes by event id (LRU).
class _QuoteHeights {
  static const int _maxEntries = 500;
  static final LinkedHashMap<String, double> _heights =
      LinkedHashMap<String, double>();

  static double? get(String? id) => id == null ? null : _heights[id];

  static void put(String id, double height) {
    if (_heights[id] == height) return;
    _heights.remove(id);
    _heights[id] = height;
    if (_heights.length > _maxEntries) _heights.remove(_heights.keys.first);
  }
}

class _RecordHeight extends SingleChildRenderObjectWidget {
  final String id;

  const _RecordHeight({required this.id, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRecordHeight(id);

  @override
  void updateRenderObject(
      BuildContext context, _RenderRecordHeight renderObject) {
    renderObject.id = id;
  }
}

class _RenderRecordHeight extends RenderProxyBox {
  String id;

  _RenderRecordHeight(this.id);

  @override
  void performLayout() {
    super.performLayout();
    _QuoteHeights.put(id, size.height);
  }
}
