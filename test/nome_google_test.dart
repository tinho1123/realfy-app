import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/screens/abertura.dart';
import 'package:realfy/screens/conta.dart';
import 'package:realfy/state/diario.dart';
import 'package:realfy/widgets/tema.dart';

class _RepoMemoria implements Repositorio {
  final cfg = <String, String>{};
  @override
  Future<Map<String, Dia>> carregarDias() async => {};
  @override
  Future<void> salvarDia(Dia dia) async {}
  @override
  Future<void> salvarDias(Iterable<Dia> dias) async {}
  @override
  Future<List<ChatMsg>> carregarChat() async => [];
  @override
  Future<void> salvarChat(List<ChatMsg> msgs) async {}
  @override
  Future<String?> lerConfig(String chave) async => cfg[chave];
  @override
  Future<void> salvarConfig(String chave, String? valor) async => valor == null ? cfg.remove(chave) : cfg[chave] = valor;
}

Widget _app(Diario s) => MaterialApp(theme: temaRealfy(Cores.claro, Brightness.light), home: Apresentacao(s: s));

String _campo(WidgetTester t) => t.widget<TextField>(find.byType(TextField)).controller!.text;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('usa só o primeiro nome da conta Google', () {
    expect(primeiroNomeGoogle('Wellington Carvalho'), 'Wellington');
    expect(primeiroNomeGoogle('  Ana  '), 'Ana');
    expect(primeiroNomeGoogle(''), '');
  });

  testWidgets('nome da conta Google preenche "Como podemos te chamar?" mesmo chegando depois', (t) async {
    final s = Diario(_RepoMemoria());
    await s.carregar();
    await t.pumpWidget(_app(s));
    await t.tap(find.text('Pular'));
    await t.pumpAndSettle();
    expect(find.text('Como podemos te chamar?'), findsOneWidget);
    expect(_campo(t), '');

    // O login termina com a apresentação já aberta.
    s.setNome('Wellington');
    await t.pump();
    expect(_campo(t), 'Wellington');

    // Dá para trocar.
    await t.enterText(find.byType(TextField), 'Tinho');
    await t.tap(find.text('Começar'));
    await t.pump();
    expect(s.nome, 'Tinho');
    expect(s.apresentado, isTrue);
  });

  testWidgets('não apaga o que a pessoa já digitou', (t) async {
    final s = Diario(_RepoMemoria());
    await s.carregar();
    await t.pumpWidget(_app(s));
    await t.tap(find.text('Pular'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Tinho');
    s.setNome('Wellington');
    await t.pump();
    expect(_campo(t), 'Tinho');
  });
}
