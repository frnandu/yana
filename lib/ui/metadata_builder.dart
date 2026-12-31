import 'package:flutter/widgets.dart';
import 'package:ndk/entities.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../provider/metadata_provider.dart';

/// Builds with the [Metadata] of [pubkey].
///
/// Reads [MetadataProvider]'s memory cache while building, asks for a load
/// once when the metadata is not there, and rebuilds only when the metadata
/// of this [pubkey] changes. Use it in list items instead of a
/// `FutureBuilder(future: metadataProvider.getMetadata(...))`, which queries
/// the DB on every build and builds twice.
class MetadataBuilder extends StatefulWidget {
  const MetadataBuilder({
    super.key,
    required this.pubkey,
    required this.builder,
  });

  final String pubkey;

  final Widget Function(BuildContext context, Metadata? metadata) builder;

  @override
  State<MetadataBuilder> createState() => _MetadataBuilderState();
}

class _MetadataBuilderState extends State<MetadataBuilder> {
  @override
  void initState() {
    super.initState();
    _request();
  }

  @override
  void didUpdateWidget(MetadataBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pubkey != widget.pubkey) {
      _request();
    }
  }

  void _request() {
    if (metadataProvider.getCachedMetadata(widget.pubkey) == null) {
      metadataProvider.getMetadata(widget.pubkey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final metadata = context.select<MetadataProvider, Metadata?>(
      (provider) => provider.getCachedMetadata(widget.pubkey),
    );
    return widget.builder(context, metadata);
  }
}
