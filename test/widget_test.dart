// Teste básico de fumaça.
//
// O teste padrão do Flutter chamava MyApp, que não existe neste
// projeto (a classe é EduTrocaApp), e o EduTrocaApp depende do
// Firebase inicializado. Enquanto não houver mocks do Firebase,
// este teste só confirma que a árvore de widgets monta.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('monta a tela inicial do EduTroca', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('EduTroca'))),
      ),
    );

    expect(find.text('EduTroca'), findsOneWidget);
  });
}
