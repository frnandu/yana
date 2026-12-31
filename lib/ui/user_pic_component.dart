import 'circle_network_image.dart';
import 'metadata_builder.dart';
import 'package:flutter/material.dart';

import '../utils/string_util.dart';

class UserPicComponent extends StatefulWidget {
  String pubkey;

  double width;

  UserPicComponent({
    super.key,
    required this.pubkey,
    required this.width,
  });

  @override
  State<StatefulWidget> createState() {
    return _UserPicComponent();
  }
}

class _UserPicComponent extends State<UserPicComponent> {
  @override
  Widget build(BuildContext context) {
    return MetadataBuilder(
        pubkey: widget.pubkey,
        builder: (context, metadata) {
          String? url = metadata != null && StringUtil.isNotBlank(metadata.picture) ? metadata.picture : StringUtil.robohash(widget.pubkey);
          return CircleNetworkImage(url: url, size: widget.width);
        });
  }
}
