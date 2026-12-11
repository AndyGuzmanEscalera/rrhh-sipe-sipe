import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/pickers/institutional_time_picker.dart';

void main() {
  testWidgets('el incremento modifica la vista previa y la hora confirmada',
      (tester) async {
    String? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
            builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showInstitutionalTimePicker(
                        context: context, initialValue: '08:15');
                  },
                  child: const Text('Abrir'),
                )),
      ),
    ));
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(find.text('09:15'), findsNWidgets(2));
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '09:15');
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(result, '09:15');
  });
}
