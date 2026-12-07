import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/logic/prescricao.dart';
import 'package:realfy/logic/regras.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/models/perfil.dart';
import 'package:realfy/models/treino_personalizado.dart';
import 'package:realfy/screens/monte_treino.dart';
import 'package:realfy/servicos/compras.dart';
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

Perfil _perfil(String exp) => Perfil(
  objetivo: 'massa',
  sexo: 'm',
  idade: 27,
  pesoKg: 80,
  alturaCm: 180,
  experiencia: exp,
  dias: 3,
  atividade: 'sentado',
  saudeSim: [],
  inicio: '2026-11-16',
);

TreinoPersonalizado _peito() => TreinoPersonalizado(
  id: 't1',
  nome: 'Peito e tríceps',
  itens: [
    ItemTreino(variante: 'supino-halter', series: 4, repMin: 6, repMax: 10, descansoSeg: 120),
    ItemTreino(variante: 'supino-barra', series: 2, repMin: 10, repMax: 15, descansoSeg: 75),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Plano.carregar);
  tearDown(() {
    treinosPersonalizados = {};
    semanaPersonalizada = null;
    perfilAtual = null;
  });

  test('treino montado: séries, repetições e descanso da pessoa valem, mesmo com avaliação', () {
    perfilAtual = _perfil('nunca'); // avaliação daria 3×8–12 (2 séries nas 2 primeiras semanas)
    treinosPersonalizados = {'t1': _peito()};
    final tr = treinoDe('p:t1')!;
    expect(tr.nome, 'Peito e tríceps');
    expect(tr.ex.map((e) => e.k), ['supino-halter', 'supino-barra']);
    final e = tr.ex.first, v = variante({}, e, '2026-11-17');
    expect(v.id, 'supino-halter'); // a variante escolhida vem primeiro
    expect(e.v.length, greaterThan(1)); // "Fazer de outro jeito" continua funcionando
    expect(nSeries(e.s, '2026-11-17'), 4);
    expect(faixa(e, v), [6, 10]);
    expect(descansoDe(e), '2 min');
    expect(descansoDe(tr.ex[1]), '1 min 15 s');
    // os do plano continuam seguindo a avaliação
    expect(nSeries(plano.treinos['A']!.ex.first.s, '2026-11-17'), 2);
  });

  test('tipo do treino montado: nome, sigla e musculação', () {
    treinosPersonalizados = {'t1': _peito()};
    expect(isMusc('p:t1'), isTrue);
    expect(isMusc('cardio'), isFalse);
    expect(nomeTipo('p:t1'), 'Peito e tríceps');
    expect(nomeTipo('p:sumiu'), 'Treino apagado');
    expect(treinoDe('p:sumiu'), isNull);
    expect(siglaTipo('p:t1'), 'P');
    expect(siglaTipo('A'), 'A');
    expect(nomeTipo('cardio'), plano.tipoNome['cardio']);
  });

  test('semana configurada vale no lugar da do plano', () {
    treinosPersonalizados = {'t1': _peito()};
    semanaPersonalizada = {0: 'descanso', 1: 'p:t1', 2: 'cardio', 3: 'A', 4: 'descanso', 5: 'B', 6: 'descanso'};
    expect(tipoDo({}, '2026-12-07'), 'p:t1'); // segunda
    expect(tipoDo({}, '2026-12-10'), 'descanso'); // quinta
    expect(resumoTreino({}, '2026-12-07'), startsWith('Peito e tríceps'));
  });

  test('limite de musculação: 3 dias para iniciante, livre para intermediário', () {
    final s4 = {0: 'descanso', 1: 'A', 2: 'B', 3: 'C', 4: 'p:t1', 5: 'cardio', 6: 'descanso'};
    expect(semanaValida(s4, _perfil('iniciante')), isFalse);
    expect(semanaValida(s4, null), isFalse); // sem avaliação conta como iniciante
    expect(semanaValida(s4, _perfil('intermediario')), isTrue);
    expect(avisosSemana(s4, _perfil('iniciante')).first, contains('máximo é 3'));

    final seguidos = {0: 'descanso', 1: 'A', 2: 'A', 3: 'cardio', 4: 'descanso', 5: 'B', 6: 'descanso'};
    expect(semanaValida(seguidos, _perfil('iniciante')), isTrue);
    expect(avisosSemana(seguidos, _perfil('iniciante')), [contains('dois dias seguidos')]);

    final semDescanso = {for (var d = 0; d < 7; d++) d: d.isOdd ? 'A' : 'cardio'};
    expect(avisosSemana(semDescanso, _perfil('intermediario')), [contains('descanso')]);
  });

  test('Diario: compra, salvar, apagar (semana volta a descanso) e backup', () async {
    final repo = _RepoMemoria(), s = Diario(repo);
    await s.carregar();
    expect(s.liberado(produtoMonteSeuTreino), isFalse);
    s.registrarCompra(const Compra(produtoMonteSeuTreino, ''));
    expect(s.liberado(produtoMonteSeuTreino), isTrue);

    s.salvarTreino(_peito());
    s.setSemana({0: 'descanso', 1: 'p:t1', 2: 'cardio', 3: 'A', 4: 'cardio', 5: 'p:t1', 6: 'descanso'});
    expect(semanaPadrao[1], 'p:t1');

    // recarregar do armazenamento mantém tudo
    final s2 = Diario(repo);
    await s2.carregar();
    expect(s2.liberado(produtoMonteSeuTreino), isTrue);
    expect(s2.treinos['t1']!.itens.first.series, 4);
    expect(s2.semana![5], 'p:t1');

    final backup = s2.exportar();
    expect((jsonDecode(backup) as Map)['treinos'], hasLength(1));

    s2.apagarTreino('t1');
    expect(s2.treinos, isEmpty);
    expect(semanaPadrao[1], 'descanso');
    expect(semanaPadrao[3], 'A');

    // importar o backup traz o treino e a semana de volta
    s2.importar(backup);
    expect(treinoDe('p:t1')?.nome, 'Peito e tríceps');
    expect(semanaPadrao[1], 'p:t1');

    // backup só com treinos (sem semana): soma aos treinos do celular e a semana continua válida
    s2.salvarTreino(
      TreinoPersonalizado(
        id: 't2',
        nome: 'Costas',
        itens: [ItemTreino(variante: 'supino-halter', series: 3, repMin: 8, repMax: 12, descansoSeg: 90)],
      ),
    );
    s2.setSemana({...s2.semana!, 3: 'p:t2'});
    s2.importar(
      jsonEncode({
        'app': 'realfy',
        'days': {},
        'treinos': [_peito().toJson()],
      }),
    );
    expect(s2.treinos.keys, containsAll(['t1', 't2']));
    expect(treinoDe(semanaPadrao[3]!)?.nome, 'Costas');
    // semana do backup apontando para treino que não existe vira descanso
    s2.importar(
      jsonEncode({
        'app': 'realfy',
        'days': {},
        'semana': {'0': 'descanso', '1': 'p:sumiu', '2': 'A', '3': 'cardio', '4': 'B', '5': 'cardio', '6': 'C'},
      }),
    );
    expect(semanaPadrao[1], 'descanso');
    expect(semanaPadrao[2], 'A');

    s2.setSemana(null);
    expect(semanaPadrao, plano.semanaPadrao);
  });

  testWidgets('tela de venda em modo de teste libera sem cobrar e abre o editor', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = Diario(_RepoMemoria());
    await s.carregar();
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: TelaVendaMonteTreino(s: s, k: '2026-12-07'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Preço a definir'), findsOneWidget);
    await t.tap(find.text('Liberar (teste, sem cobrança)'));
    await t.pumpAndSettle();
    await t.tap(find.text('Liberar'));
    await t.pumpAndSettle();
    expect(s.liberado(produtoMonteSeuTreino), isTrue);
    expect(find.text('Novo treino'), findsOneWidget);
  });

  testWidgets('minha semana: iniciante não salva 4 dias de musculação', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = Diario(_RepoMemoria());
    await s.carregar();
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: TelaMinhaSemana(s: s),
      ),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('dias de musculação (máx. 3)'), findsOneWidget);
    // terça (cardio no plano) vira Treino A → 4 dias
    await t.tap(find.text(nomeTipo('cardio')).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Treino A').last);
    await t.pumpAndSettle();
    expect(find.textContaining('4 dias de musculação'), findsOneWidget);
    final botao = t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Salvar semana'));
    expect(botao.onPressed, isNull);
  });

  testWidgets('editor: escolhe exercício no catálogo, ajusta séries e salva', (t) async {
    t.view.physicalSize = const Size(1080, 3200);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = Diario(_RepoMemoria());
    await s.carregar();
    s.registrarCompra(const Compra(produtoMonteSeuTreino, ''));
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: TextButton(onPressed: () => abrirMonteSeuTreino(ctx, s, '2026-12-07'), child: const Text('abrir')),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(find.text('Novo treino'), findsOneWidget);
    await t.tap(find.text('Exercício'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'supino reto com halteres');
    await t.pumpAndSettle();
    await t.tap(find.text('Supino reto com halteres'));
    await t.pumpAndSettle();
    expect(find.text('Supino reto com halteres'), findsOneWidget);
    // séries: 3 → 5
    await t.tap(find.text('3'));
    await t.pumpAndSettle();
    await t.tap(find.text('5').last);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Peito');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(s.treinos.values.single.nome, 'Peito');
    expect(s.treinos.values.single.itens.single.variante, 'supino-halter');
    expect(s.treinos.values.single.itens.single.series, 5);
    expect(find.text('abrir'), findsOneWidget);
  });
}
