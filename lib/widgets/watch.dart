import 'package:material_ui/material_ui.dart';

/// StreamBuilder with shared loading and error states. The stream is created
/// once, so rebuilds don't resubscribe.
class Watch<T> extends StatefulWidget {
  const Watch({
    super.key,
    required this.stream,
    required this.builder,
    this.initialData,
    this.streamKey,
  });

  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;
  final T? initialData;

  /// Recreates the stream when this value changes. Omit for a stable stream.
  final Object? streamKey;

  @override
  State<Watch<T>> createState() => _WatchState<T>();
}

class _WatchState<T> extends State<Watch<T>> {
  late Stream<T> _stream;

  @override
  void initState() {
    super.initState();
    _stream = widget.stream();
  }

  @override
  void didUpdateWidget(covariant Watch<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.streamKey != widget.streamKey) {
      _stream = widget.stream();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<T>(
      stream: _stream,
      initialData: widget.initialData,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        return widget.builder(context, snapshot.data as T);
      },
    );
  }
}
