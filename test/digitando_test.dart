import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/widgets/digitando.dart';
import 'package:realfy/widgets/tema.dart';

Widget _app({bool semAnimacao = false}) => MaterialApp(
  theme: temaRealfy(Cores.claro, Brightness.light),
  home: MediaQuery(
    data: MediaQueryData(size: const Size(400, 800), disableAnimations: semAnimacao),
    child: const Scaffold(body: BalaoDigitando(atraso: Duration(seconds: 3))),
  ),
);

void main() {
  testWidgets('balão: pontinhos primeiro, skeleton depois do atraso', (t) async {
    await t.pumpWidget(_app());
    expect(find.byKey(const ValueKey('pontos')), findsOneWidget);
    expect(find.byKey(const ValueKey('skeleton')), findsNothing);

    await t.pump(const Duration(seconds: 2));
    expect(find.byKey(const ValueKey('pontos')), findsOneWidget);

    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('skeleton')), findsOneWidget);
    expect(find.text('Montando a resposta…'), findsOneWidget);

    // Sai da tela sem deixar timer/animação pendurados.
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('balão: com "remover animações" fica parado', (t) async {
    await t.pumpWidget(_app(semAnimacao: true));
    expect(t.hasRunningAnimations, isFalse);
    await t.pump(const Duration(seconds: 4));
    expect(find.byKey(const ValueKey('skeleton')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
