import 'package:material_ui/material_ui.dart';

/// Reloads a Gemini result when [token] changes.
class GeminiLoad<T> extends StatefulWidget {
  final Object token;
  final Future<T?> Function() load;
  final Widget Function(BuildContext context, T value) builder;
  final Widget? loading;
  final Widget? empty;

  const GeminiLoad({
    super.key,
    required this.token,
    required this.load,
    required this.builder,
    this.loading,
    this.empty,
  });

  @override
  State<GeminiLoad<T>> createState() => _GeminiLoadState<T>();
}

class _GeminiLoadState<T> extends State<GeminiLoad<T>> {
  late Future<T?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  @override
  void didUpdateWidget(covariant GeminiLoad<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token) {
      _future = widget.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return widget.loading ??
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'OpenAI n\'a pas pu analyser ce contexte. Réessayez.',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          );
        }
        final value = snapshot.data;
        if (value == null) {
          return widget.empty ?? const SizedBox.shrink();
        }
        return widget.builder(context, value);
      },
    );
  }
}
