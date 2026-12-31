import '../circle_network_image.dart';
import '../metadata_builder.dart';
import 'package:flutter/material.dart';
import 'package:yana/utils/router_path.dart';
import 'package:go_router/go_router.dart';

import '../simple_name_component.dart';

class ReactionEventMetadataComponent extends StatefulWidget {
  String pubkey;

  ReactionEventMetadataComponent({
    super.key,
    required this.pubkey,
  });

  @override
  State<StatefulWidget> createState() {
    return _ReactionEventMetadataComponent();
  }
}

class _ReactionEventMetadataComponent
    extends State<ReactionEventMetadataComponent> {
  static const double IMAGE_WIDTH = 30;

  @override
  Widget build(BuildContext context) {
    return MetadataBuilder(
        pubkey: widget.pubkey,
        builder: (context, metadata) {
          List<Widget> list = [];

          var name = SimpleNameComponent.getSimpleName(widget.pubkey, metadata);

          list.add(CircleNetworkImage(
            url: metadata?.picture,
            size: IMAGE_WIDTH,
          ));

          list.add(Container(
            margin: EdgeInsets.only(left: 5),
            child: Text(
              name,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          ));

          return GestureDetector(
            onTap: () {
              context.push(RouterPath.USER, extra: widget.pubkey);
            },
            child: Container(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: list,
              ),
            ),
          );
        });
  }
}
