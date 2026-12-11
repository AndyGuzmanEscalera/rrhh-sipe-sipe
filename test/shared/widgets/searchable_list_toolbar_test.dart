import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';

void main() {
  testWidgets('contador, limpieza y recarga conservan la interacción local',
      (tester) async {
    const rows = ['María Ávila 555', 'José López 333'];
    var query = '';
    var loading = false;
    var requests = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
      body: StatefulBuilder(
          builder: (_, setState) => SearchableListToolbar(
                label: 'Buscar',
                query: query,
                loading: loading,
                count:
                    rows.where((row) => matchesListSearch(query, [row])).length,
                onChanged: (value) => setState(() => query = value),
                onRefresh: () => setState(() {
                  requests++;
                  loading = true;
                }),
              )),
    )));
    for (final text in ['m', 'mar', 'maria 555']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
      expect(requests, 0);
    }
    expect(find.text('1 resultados'), findsOneWidget);
    await tester.tap(find.byTooltip('Recargar listado'));
    await tester.pump();
    expect(query, 'maria 555');
    expect(requests, 1);
    expect(
      tester
          .widget<IconButton>(find.descendant(
            of: find.byType(ListRefreshButton),
            matching: find.byType(IconButton),
          ))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('Limpiar búsqueda'));
    await tester.pump();
    expect(find.text('2 resultados'), findsOneWidget);
    expect(requests, 1);
  });
}
