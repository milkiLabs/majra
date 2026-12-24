import 'package:material_ui/material_ui.dart';

/// StreamBuilder with shared loading and error states. The stream is created
/// once, so rebuilds don't resubscribe.
class Watch<T> extends StatefulWidget {
  const Watch({
    super.key,
    required this.stream,
    required this.builder,
    this.initialData,
  });

  final Stream<T> Function() stream;
  final Widget Function(BuildContext context, T data) builder;
  final T? initialData;

  @override
  State<Watch<T>> createState() => _WatchState<T>();
}

class _WatchState<T> extends State<Watch<T>> {
  late final Stream<T> _stream = widget.stream();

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
