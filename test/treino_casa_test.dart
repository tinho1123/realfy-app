import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/logic/prescricao.dart';
import 'package:realfy/logic/regras.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/models/perfil.dart';
import 'package:realfy/models/treino_personalizado.dart';
import 'package:realfy/screens/catalogo.dart';
import 'package:realfy/screens/sessao_treino.dart';
import 'package:realfy/screens/treino.dart';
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

Future<Diario> _diario() async {
  final s = Diario(_RepoMemoria());
  await s.carregar();
  s.setNome('Wellington');
  return s;
}

Perfil _perfil({String local = 'academia'}) => Perfil(
  objetivo: 'massa',
  sexo: 'm',
  idade: 27,
  pesoKg: 80,
  alturaCm: 180,
  experiencia: 'nunca',
  dias: 3,
  local: local,
  atividade: 'sentado',
  saudeSim: [],
  inicio: '2026-11-16',
);

Widget _app(Diario s, Widget Function() tela) => MaterialApp(
  theme: temaRealfy(Cores.claro, Brightness.light),
  home: Scaffold(
    body: ListenableBuilder(listenable: s, builder: (_, _) => tela()),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Plano.carregar);
  tearDown(() => perfilAtual = null);

  // Quarta-feira: Treino B no plano padrão.
  const quarta = '2026-12-09';

  test('treinos em casa: A, B e C, sem equipamento de academia e com vídeo e desenho', () {
    final poses = jsonDecode(File('assets/poses.json').readAsStringSync()) as Map;
    for (final t in tiposCasa) {
      final tr = plano.treinos[t]!;
      expect(tr.ex, isNotEmpty);
      expect(isMusc(t), isTrue);
      expect(isCasa(t), isTrue);
      for (final e in tr.ex) {
        for (final p in e.poses) {
          expect(poses.containsKey(p), isTrue, reason: '${e.k}: desenho $p');
        }
        for (final v in e.v) {
          expect(temCargaAcademia(v), isFalse, reason: '${v.id} usa equipamento de academia');
          expect(v.yt, isNotNull, reason: '${v.id} sem vídeo');
          for (final p in v.poses ?? <String>[]) {
            expect(poses.containsKey(p), isTrue, reason: '${v.id}: desenho $p');
          }
        }
      }
    }
    // Casa C reaproveita os exercícios (mesmo histórico e mesma escolha de variante).
    expect(identical(plano.treinos['CC']!.ex.first, plano.treinos['CA']!.ex.first), isTrue);
    expect(identical(plano.treinos['CB']!.ex.firstWhere((e) => e.k == 'prancha'), plano.treinos['B']!.ex.firstWhere((e) => e.k == 'prancha')), isTrue);
  });

  test('puxada em casa só com mochila e superman: nada de mesa, barra, porta ou apoio para puxar', () {
    final proibido = RegExp(r'\b(mesa|barra|porta|toalha na porta|cabo de vassoura)\b', caseSensitive: false);
    for (final t in tiposCasa) {
      for (final e in plano.treinos[t]!.ex.where((e) => e.casa)) {
        for (final v in e.v) {
          expect(proibido.hasMatch('${v.nome} ${v.tec ?? ''} ${e.tec}'), isFalse, reason: v.id);
        }
      }
    }
    final costas = plano.treinos['CA']!.ex.where((e) => e.musculos!.p.contains('dorsal')).expand((e) => e.v.map((v) => v.id)).toList();
    expect(costas, ['remada-mochila']);
    expect(plano.treinos['CA']!.ex.any((e) => e.k == 'superman'), isTrue);
  });

  test('troca do treino do dia: equivalente em casa', () {
    expect(equivalenteCasa('A'), 'CA');
    expect(equivalenteCasa('B'), 'CB');
    expect(equivalenteCasa('C'), 'CC');
    expect(equivalenteCasa('p:1'), 'CC');
    expect(nomeTipo('CA'), 'Treino em casa A');
    expect(siglaTipo('CB'), 'B');
  });

  test('avaliação em casa monta a semana com os treinos em casa', () {
    expect(semanaPara(3, casa: true).values.where((t) => tiposCasa.contains(t)).length, 3);
    expect(semanaPara(2, casa: true)[1], 'CA');
    expect(semanaPara(3)[1], 'A');
    final p = _perfil(local: 'casa');
    expect(prescrever(p).semana[3], 'CB');
    expect(prescrever(p).diasMusc, 3);
    final volta = Perfil.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(volta.local, 'casa');
    expect(Perfil.fromJson({}).local, 'academia');
    expect(perfilTexto(p), contains('em casa'));
  });

  test('faixa e sugestões do peso do corpo', () {
    perfilAtual = _perfil(); // faixa da avaliação: 8–12
    final flexao = plano.treinos['CA']!.ex.first, v = flexao.v.first;
    expect(faixa(flexao, v), [6, 15]); // casa usa a faixa do exercício
    expect(faixa(plano.treinos['A']!.ex.first, plano.treinos['A']!.ex.first.v.first), [8, 12]);
    expect(soPesoDoCorpo(v), isTrue);
    expect(sugestao(flexao, v, null, quarta), contains('Primeira vez'));
    final uv = UltimaVez('2026-12-07', [Serie(reps: 15, ok: true), Serie(reps: 15, ok: true)]);
    expect(sugestao(flexao, v, uv, quarta), contains('Fazer de outro jeito'));
    final mochila = plano.treinos['CA']!.ex.firstWhere((e) => e.k == 'remadaMochila').v.first;
    expect(equipamento(mochila), 'Mochila');
    expect(temCargaAcademia(mochila), isFalse);
    expect(fmtSets([Serie(reps: 12), Serie(kg: 5, reps: 10)]), '12 rep, 5 × 10');
    expect(nomeVariante('flexao-joelhos'), 'Flexão com joelhos no chão');
  });

  test('catálogo: casa e academia, cada exercício uma vez só', () {
    final itens = itensCatalogo();
    expect(itens.map((x) => x.v.id).toSet().length, itens.length);
    expect(itens.where((x) => x.casa).length, greaterThanOrEqualTo(20));
    expect(itens.where((x) => !x.casa).length, 67);
  });

  test('treino montado guarda se é em casa', () {
    final t = TreinoPersonalizado(id: '1', nome: 'Casa', itens: [], local: 'casa');
    final volta = TreinoPersonalizado.fromJson(jsonDecode(jsonEncode(t.toJson())));
    expect(volta.local, 'casa');
    expect(volta.copia().local, 'casa');
    expect(TreinoPersonalizado.fromJson({'id': 2}).local, 'academia');
  });

  testWidgets('Treinar em casa hoje troca o treino do dia', (t) async {
    await t.binding.setSurfaceSize(const Size(800, 2600));
    final s = await _diario();
    await t.pumpWidget(_app(s, () => TelaTreino(s: s, k: quarta)));
    expect(find.text('Treinos em casa (sem equipamento)'), findsOneWidget);
    await t.tap(find.text('Não vai dar para ir? Treinar em casa hoje'));
    await t.pumpAndSettle();
    expect(find.text('sugerido'), findsOneWidget); // B → Casa B
    await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Treino em casa B')));
    await t.pumpAndSettle();
    expect(find.byType(SessaoTreino), findsOneWidget); // abriu a sessão guiada
    expect(tipoDo(s.dias, quarta), 'CB');
    await t.pumpWidget(const SizedBox()); // fecha a sessão
    await t.pumpWidget(_app(s, () => TelaTreino(s: s, k: quarta)));
    await t.pumpAndSettle();
    expect(find.text('Voltar para o Treino B'), findsOneWidget);
    await t.tap(find.text('Voltar para o Treino B'));
    await t.pump();
    expect(tipoDo(s.dias, quarta), 'B');
  });

  testWidgets('sessão em casa: sem teste de carga e "Deixar para depois"', (t) async {
    await t.binding.setSurfaceSize(const Size(800, 2600));
    final s = await _diario();
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: SessaoTreino(s: s, k: quarta, tipo: 'CA'),
      ),
    );
    await t.pump();
    expect(find.text('Flexão de braço'), findsOneWidget);
    expect(find.text('Deixar para depois'), findsOneWidget);
    expect(find.text('Teste de carga'), findsNothing);
    expect(find.text('peso do corpo'), findsWidgets);
    expect(tipoDo(s.dias, quarta), 'CA');
  });
}
