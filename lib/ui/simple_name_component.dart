import 'package:ndk/entities.dart';
import 'metadata_builder.dart';
import 'package:flutter/material.dart';
import 'package:yana/nostr/nip19/nip19.dart';
import 'package:yana/utils/string_util.dart';


class SimpleNameComponent extends StatefulWidget {
  static String getSimpleName(String pubkey, Metadata? metadata) {
    String? name;
    if (metadata != null) {
      if (StringUtil.isNotBlank(metadata.displayName)) {
        name = metadata.displayName;
      } else if (StringUtil.isNotBlank(metadata.name)) {
        name = metadata.name;
      }
    }
    if (StringUtil.isBlank(name)) {
      name = Nip19.encodeSimplePubKey(pubkey);
    }

    return name!;
  }

  String pubkey;

  TextStyle? textStyle;

  SimpleNameComponent({
    required this.pubkey,
    this.textStyle,
  });

  @override
  State<StatefulWidget> createState() {
    return _SimpleNameComponent();
  }
}

class _SimpleNameComponent extends State<SimpleNameComponent> {
  @override
  Widget build(BuildContext context) {
    return MetadataBuilder(
        pubkey: widget.pubkey,
        builder: (context, metadata) {
          var name = SimpleNameComponent.getSimpleName(widget.pubkey, metadata);
          return Text(
            name,
            style: widget.textStyle,
          );
        });
  }
}
