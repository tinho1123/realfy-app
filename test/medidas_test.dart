import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/logic/medidas.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/screens/medidas.dart';
import 'package:realfy/servicos/notificacoes.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Plano.carregar);

  test('medidas vão e voltam no JSON do dia (e no backup)', () {
    final d = Dia('2026-12-13')..medidas = {'cintura': 84.5, 'braco': 33};
    final back = Dia.fromJson(d.date, d.copia().toJson());
    expect(back.medidas, {'cintura': 84.5, 'braco': 33.0});
    expect(Dia('2026-12-14').toJson().containsKey('medidas'), isFalse);
  });

  test('pontos, variação e validação', () {
    final dias = {
      '2027-01-10': Dia('2027-01-10')..medidas = {'cintura': 83.0, 'braco': 34.0},
      '2026-12-13': Dia('2026-12-13')..medidas = {'cintura': 84.5},
      '2026-12-20': Dia('2026-12-20')..pesoKg = 80,
    };
    expect(pontosMedida(dias, 'cintura'), [('2026-12-13', 84.5), ('2027-01-10', 83.0)]);
    expect(variacaoMedida(dias, 'cintura'), -1.5);
    expect(variacaoMedida(dias, 'braco'), isNull);
    expect(diasComMedidas(dias), ['2026-12-13', '2027-01-10']);
    expect(medidaValida(84), isTrue);
    expect(medidaValida(8), isFalse);
    expect(medidaValida(845), isFalse);
  });

  test('lembrete de medidas começa desligado e é salvo', () {
    expect(Lembretes.ler(null).medidas, isFalse);
    expect(Lembretes.ler('{"medidas":true}').medidas, isTrue);
    expect(Lembretes.fromJson((Lembretes()..medidas = true).toJson()).medidas, isTrue);
  });

  testWidgets('anotar medidas pela folha salva no dia e mostra no cartão', (t) async {
    await t.binding.setSurfaceSize(const Size(800, 2000));
    final s = Diario(_RepoMemoria());
    await s.carregar();
    const k = '2026-12-13';
    s.alterar('2026-11-15', (d) => d.medidas = {'cintura': 86});
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: s,
            builder: (_, _) => ListView(
              children: [CartaoMedidas(s: s, k: k)],
            ),
          ),
        ),
      ),
    );
    expect(find.text('hoje é dia de medir'), findsOneWidget);
    await t.tap(find.text('Anotar medidas de hoje'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Cintura'), '8');
    await t.tap(find.text('Salvar medidas'));
    await t.pump();
    expect(find.textContaining('Confira cintura'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Cintura'), '84,5');
    await t.enterText(find.widgetWithText(TextField, 'Braço'), '33');
    await t.tap(find.text('Salvar medidas'));
    await t.pumpAndSettle();
    expect(s.dia(k).medidas, {'cintura': 84.5, 'braco': 33.0});
    expect(find.text('84,5 cm'), findsOneWidget);
    expect(find.text('-1,5 cm'), findsOneWidget);
    expect(find.text('Editar medidas de hoje'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
