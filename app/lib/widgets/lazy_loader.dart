import 'package:flutter/material.dart';

import 'async_loader.dart';

/// Lista com carregamento sob demanda (lazy loading): busca só a primeira
/// página ao abrir e as próximas quando a rolagem chega perto do fim.
///
/// O [builder] monta a lista rolável e deve colocar o [footer] depois do
/// último item: ele mostra o progresso, ou o erro com "tentar novamente".
/// Puxar para atualizar recomeça da primeira página.
class LazyLoader<T> extends StatefulWidget {
  const LazyLoader({
    super.key,
    required this.fetch,
    required this.builder,
    this.keyOf,
    this.pageSize = 12,
  });

  /// Busca até [limit] itens a partir de [offset].
  final Future<List<T>> Function(int offset, int limit) fetch;

  /// Identifica um item, para nunca mostrá-lo duas vezes.
  final Object Function(T item)? keyOf;

  final int pageSize;

  final Widget Function(
    BuildContext context,
    List<T> items,
    bool hasMore,
    Widget footer,
  )
  builder;

  @override
  State<LazyLoader<T>> createState() => _LazyLoaderState<T>();
}

class _LazyLoaderState<T> extends State<LazyLoader<T>> {
  final List<T> _items = [];
  final Set<Object> _seen = {};
  bool _loading = false;
  bool _hasMore = true;
  Object? _error;

  /// Respostas de antes de um "puxar para atualizar" são descartadas.
  int _generation = 0;

  /// Quanto falta rolar para o fim, em pixels, para buscar a próxima página.
  static const _threshold = 300.0;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _reload() async {
    _generation++;
    setState(() {
      _items.clear();
      _seen.clear();
      _hasMore = true;
      _loading = false;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.fetch(_items.length, widget.pageSize);
      if (!mounted || generation != _generation) return;
      var added = 0;
      for (final item in page) {
        final key = widget.keyOf?.call(item) ?? item as Object;
        if (_seen.add(key)) {
          _items.add(item);
          added++;
        }
      }
      setState(() {
        _loading = false;
        // Página curta ou sem nada novo: não há mais o que buscar.
        _hasMore = page.length >= widget.pageSize && added > 0;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  bool _onNotification(Notification notification) {
    final ScrollMetrics? metrics = notification is ScrollNotification
        ? notification.metrics
        : notification is ScrollMetricsNotification
        ? notification.metrics
        : null;
    if (metrics != null && metrics.extentAfter < _threshold) {
      // Fora da fase de layout: o aviso pode chegar durante um quadro.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadMore();
      });
    }
    return false;
  }

  Widget _footer() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: FilledButton.tonal(
            onPressed: _loadMore,
            child: const Text('Não foi possível carregar mais. Tentar de novo'),
          ),
        ),
      );
    }
    if (_hasMore) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      if (_error != null) {
        return MessageView(
          icon: Icons.cloud_off_outlined,
          message: '$_error',
          actionLabel: 'Tentar novamente',
          onAction: _reload,
        );
      }
      if (_hasMore) return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: NotificationListener<Notification>(
        onNotification: _onNotification,
        child: widget.builder(
          context,
          List<T>.unmodifiable(_items),
          _hasMore,
          _footer(),
        ),
      ),
    );
  }
}
