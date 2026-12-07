import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/logic/agua.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/logic/regras.dart';
import 'package:realfy/logic/resumo_semanal.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/screens/resumo_semanal.dart';
import 'package:realfy/state/diario.dart';
import 'package:realfy/util/datas.dart';
import 'package:realfy/widgets/tema.dart';

class _RepoMemoria implements Repositorio {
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
  Future<String?> lerConfig(String chave) async => null;
  @override
  Future<void> salvarConfig(String chave, String? valor) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Plano.carregar);

  test('domingo que fecha a semana (segunda a domingo)', () {
    expect(domingoDaSemana('2026-12-07'), '2026-12-13'); // segunda
    expect(domingoDaSemana('2026-12-12'), '2026-12-13'); // sábado
    expect(domingoDaSemana('2026-12-13'), '2026-12-13'); // domingo
  });

  test('semana vazia', () {
    final r = resumoSemanal({}, '2026-12-13');
    expect(r.de, '2026-12-07');
    expect(r.vazio, isTrue);
    expect(r.musMeta, 3);
    expect(r.carMeta, 3);
    expect(r.protMedia, isNull);
    expect(r.variacaoPeso, isNull);
  });

  test('treinos, proteína, sono, água, peso e recordes', () {
    final v = plano.treinos['A']!.ex.first.v.first.id;
    final dias = <String, Dia>{
      // semana anterior: pesagem e primeira vez no exercício
      '2026-11-30': Dia('2026-11-30')
        ..pesoKg = 80
        ..ex[v] = [Serie(kg: 40, reps: 10, ok: true)],
      '2026-12-07': Dia('2026-12-07')
        ..status = 'feito'
        ..pesoKg = 80.6
        ..ex[v] = [Serie(kg: 42.5, reps: 10, ok: true)]
        ..refeicoes.add(Refeicao(id: '1', hora: '12:00', desc: 'frango', prot: 140))
        ..deitou = '22:45'
        ..acordou = '06:45'
        ..aguaMl = 3500,
      '2026-12-08': Dia('2026-12-08')
        ..status = 'feito'
        ..pesoKg = 81.5
        ..pesoJejum = false
        ..refeicoes.add(Refeicao(id: '2', hora: '12:00', desc: 'ovos', prot: 100))
        ..deitou = '00:00'
        ..acordou = '06:00'
        ..aguaMl = 1000,
      '2026-12-09': Dia('2026-12-09')..status = 'pulou',
    };
    final r = resumoSemanal(dias, '2026-12-13');
    expect(r.musFeitos, 1);
    expect(r.carFeitos, 1);
    expect(r.treinosFeitos.keys, ['2026-12-07', '2026-12-08']);
    expect(r.protMedia, 120);
    expect(r.protDias, 2);
    expect(r.protNaMeta, r.protMeta <= 100 ? 2 : (r.protMeta <= 140 ? 1 : 0));
    expect(r.sonoMedia, 7);
    expect(r.sono7h, 1);
    expect(r.aguaMedia, 2250);
    expect(r.aguaNaMeta, 1);
    // prefere a pesagem em jejum
    expect(r.pesoAtual, ('2026-12-07', 80.6));
    expect(r.pesoAnterior, ('2026-11-30', 80.0));
    expect(r.variacaoPeso, 0.6);
    expect(fmtVariacao(r.variacaoPeso!), '+0,6 kg');
    expect(fmtVariacao(-0.3), '−0,3 kg');
    expect(r.recordes.single.$1, '2026-12-07');
    // semana fechada: falta é falta; em andamento: só "até agora"
    expect(destaques(r, hojeK: '2026-12-14').first, contains('Tente não deixar faltar'));
    expect(destaques(r, hojeK: '2026-12-09').first, contains('até agora'));
    final t = resumoSemanalTexto(r, nomeVariante);
    expect(t, contains('Musculação: 1/3'));
    expect(t, contains('Recordes: '));
    expect(t, contains('80,6 kg'));
  });

  testWidgets('tela do resumo abre, mostra os dados e volta uma semana', (t) async {
    t.view.physicalSize = const Size(360, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final k = hoje(), dom = domingoDaSemana(k);
    final s = Diario(_RepoMemoria())
      ..dias = {
        k: Dia(k)
          ..status = 'feito'
          ..pesoKg = 80.4
          ..aguaMl = 2000
          ..refeicoes.add(Refeicao(id: '1', hora: '12:00', desc: 'frango', prot: 45)),
      };
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: TelaResumoSemanal(s: s, domingo: dom),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Resumo da semana'), findsOneWidget);
    expect(find.text('80,4 kg'), findsOneWidget);
    expect(find.text('DESTAQUES'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.byTooltip('Semana anterior'));
    await t.pumpAndSettle();
    expect(find.text('Sem pesagem'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('meta de água de dias passados usa o peso da época', () {
    final dias = {'2026-12-01': Dia('2026-12-01')..pesoKg = 80, '2026-12-07': Dia('2026-12-07')..aguaMl = 3000, '2026-12-20': Dia('2026-12-20')..pesoKg = 100};
    // 80 kg × 35 ml + 500 (segunda é dia de treino) = 3250 ml
    expect(metaAguaDia(dias, '2026-12-07'), 3250);
    expect(resumoSemanal(dias, '2026-12-13').aguaNaMeta, 0);
  });
}
