import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_ortografia/widgets/lazy_loader.dart';

Widget _app(
  Future<List<int>> Function(int offset, int limit) fetch, {
  int pageSize = 10,
}) => MaterialApp(
  home: Scaffold(
    body: LazyLoader<int>(
      pageSize: pageSize,
      keyOf: (item) => item,
      fetch: fetch,
      builder: (context, items, hasMore, footer) => ListView(
        children: [
          for (final item in items)
            SizedBox(height: 100, child: Text('item $item')),
          footer,
        ],
      ),
    ),
  ),
);

/// O indicador de progresso anima sem parar, então `pumpAndSettle` não serve.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  testWidgets('busca a primeira página e as próximas só ao rolar', (
    tester,
  ) async {
    final calls = <(int, int)>[];
    Future<List<int>> fetch(int offset, int limit) async {
      calls.add((offset, limit));
      return [for (var i = offset; i < offset + limit && i < 25; i++) i];
    }

    await tester.pumpWidget(_app(fetch));
    await _settle(tester);

    // Só a primeira página; o resto espera a rolagem chegar perto do fim.
    expect(calls, [(0, 10)]);
    expect(find.text('item 0'), findsOneWidget);
    expect(find.text('item 15'), findsNothing);

    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await _settle(tester);
    }

    // 25 itens em 3 páginas (a terceira veio curta, então acabou).
    expect(calls, [(0, 10), (10, 10), (20, 10)]);
    expect(find.text('item 24'), findsOneWidget);
  });

  testWidgets('para de buscar quando o servidor devolve só repetidos', (
    tester,
  ) async {
    var calls = 0;
    // Um servidor que ignora offset e limit devolve sempre a lista toda.
    Future<List<int>> fetch(int offset, int limit) async {
      calls++;
      return List.generate(10, (i) => i);
    }

    await tester.pumpWidget(_app(fetch));
    await _settle(tester);
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await _settle(tester);
    }

    // Uma busca inicial e, no máximo, mais uma que só trouxe repetidos.
    expect(calls, lessThanOrEqualTo(2));
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await _settle(tester);
    }
    expect(find.text('item 0'), findsOneWidget);
  });

  testWidgets('erro na primeira página oferece tentar novamente', (
    tester,
  ) async {
    var fail = true;
    Future<List<int>> fetch(int offset, int limit) async {
      if (fail) throw Exception('sem rede');
      return [1, 2, 3];
    }

    await tester.pumpWidget(_app(fetch));
    await _settle(tester);
    expect(find.text('Tentar novamente'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Tentar novamente'));
    await _settle(tester);
    expect(find.text('item 1'), findsOneWidget);
  });
}
