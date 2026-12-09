import 'package:flutter_list_view/flutter_list_view.dart';
import 'package:ndk/shared/nips/nip25/reactions.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:yana/main.dart';
import 'package:yana/models/event_mem_box.dart';
import 'package:yana/provider/new_notifications_provider.dart';
import 'package:yana/provider/notifications_provider.dart';
import 'package:yana/ui/keep_alive_cust_state.dart';
import 'package:yana/utils/load_more_event.dart';
import 'package:yana/utils/string_util.dart';

import '../../i18n/i18n.dart';
import '../../nostr/event_kind.dart' as kind;
import '../../provider/setting_provider.dart';
import '../../ui/event/event_list_component.dart';
import '../../ui/event/reaction_event_list_component.dart';
import '../../ui/event/zap_event_list_component.dart';
import '../../ui/new_notes_updated_component.dart';
import '../../ui/placeholder/event_list_placeholder.dart';
import '../../utils/base.dart';
import '../../utils/base_consts.dart';
import '../../utils/index_taps.dart';
import '../../utils/platform_util.dart';
import '../../config/app_features.dart';

class NotificationsRouter extends StatefulWidget {
  @override
  State<StatefulWidget> createState() {
    return _NotificationsRouter();
  }
}

class _NotificationsRouter extends KeepAliveCustState<NotificationsRouter>
    with LoadMoreEvent {
  final FlutterListViewController _controller = FlutterListViewController();

  @override
  void initState() {
    super.initState();
    bindLoadMoreScroll(_controller);
    _controller.addListener(() {
      if ((notificationsProvider?.timestamp ?? null) == null) {
        notificationsProvider?.setTimestampToNewestAndSave();
      }
    });
  }

  @override
  Widget doBuild(BuildContext context) {
    if (!AppFeatures.enableNotifications || notificationsProvider == null) {
      return SizedBox.shrink();
    }
    if (indexProvider.currentTap != IndexTaps.NOTIFICATIONS) {
      return Container();
    }
    var _settingProvider = Provider.of<SettingProvider>(context);
    var _notificationsProvider = Provider.of<NotificationsProvider>(context);
    var _newNotificationsProvider =
        Provider.of<NewNotificationsProvider>(context);
    var eventBox = _notificationsProvider.eventBox;
    var events = eventBox.all();
    if (events.isEmpty) {
      return EventListPlaceholder(
        onRefresh: () {
          notificationsProvider?.refresh();
        },
      );
    }
    indexProvider.setMentionedScrollController(_controller);
    preBuild();

    var main = VisibilityDetector(
        key: const Key('feed-posts'),
        onVisibilityChanged: (visibilityInfo) {
          if (visibilityInfo.visibleFraction == 0.0) {
            notificationsProvider?.setTimestampToNewestAndSave();
          }
        },
        child: FlutterListView(
            controller: _controller,
            delegate: FlutterListViewDelegate(
              (BuildContext context, int index) {
                var event = events[index];
                event = event.copyWith(content: event.content.replaceAll('+', '❤'));
                if (event.kind == kind.EventKind.ZAP_RECEIPT &&
                    StringUtil.isBlank(event.content)) {
                  return ZapEventListComponent(event: event);
                } else if (event.kind == Reaction.kKind) {
                  return ReactionEventListComponent(
                    event: event,
                    text: "reacted ${event.content}    ",
                    renderRootEvent: true,
                  );
                } else {
                  return EventListComponent(
                    event: event,
                    showReactions: event.kind != Reaction.kKind,
                    showVideo: _settingProvider.videoPreview == OpenStatus.OPEN,
                  );
                }
              },
              childCount: events.length,
            )));

    Widget ri = RefreshIndicator(
      onRefresh: () async {
        notificationsProvider?.refresh();
      },
      child: main,
    );

    if (PlatformUtil.isTableMode()) {
      ri = GestureDetector(
        onVerticalDragUpdate: (detail) {
          _controller.jumpTo(_controller.offset - detail.delta.dy);
        },
        behavior: HitTestBehavior.translucent,
        child: ri,
      );
    }

    List<Widget> stackList = [ri];
    stackList.add(Positioned(
      top: Base.BASE_PADDING,
      child: Selector<NewNotificationsProvider, EventMemBox>(
        builder: (context, eventMemBox, child) {
          if (eventMemBox.length() <= 0) {
            return Container();
          }

          return NewNotesUpdatedComponent(
            text: I18n.of(context).message_new,
            newEvents: eventMemBox.all(),
            onTap: () {
              notificationsProvider?.mergeNewEvent();
              _controller.animateTo(0,
                  curve: Curves.ease, duration: const Duration(seconds: 1));
            },
          );
        },
        selector: (context, _provider) {
          return _provider.eventMemBox;
        },
      ),
    ));
    return Stack(
      alignment: Alignment.center,
      children: stackList,
    );
  }

  @override
  void deactivate() {
    notificationsProvider?.setTimestampToNewestAndSave();
  }

  @override
  void dispose() {
    super.dispose();
    notificationsProvider?.setTimestampToNewestAndSave();
  }

  @override
  void doQuery() {
    preQuery();
    notificationsProvider?.startSubscription();
  }

  @override
  EventMemBox getEventBox() {
    return notificationsProvider?.eventBox ?? EventMemBox();
  }

  @override
  Future<void> onReady(BuildContext context) async {}
}
