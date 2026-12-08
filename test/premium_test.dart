import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/alimentos.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/logic/plano_nutricao.dart';
import 'package:realfy/logic/prescricao.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/models/perfil.dart';
import 'package:realfy/screens/monte_nutricao.dart';
import 'package:realfy/screens/premium.dart';
import 'package:realfy/servicos/cofre.dart';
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

final _perfil = Perfil(
  objetivo: 'massa',
  sexo: 'm',
  idade: 27,
  pesoKg: 80,
  alturaCm: 180,
  experiencia: 'iniciante',
  dias: 3,
  atividade: 'sentado',
  saudeSim: [],
  inicio: '2026-11-16',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => Alimentos.usar(jsonDecode(File('assets/taco.json').readAsStringSync()) as List));

  test('sem nada: só o grátis; compra única libera só ela', () async {
    final s = Diario(_RepoMemoria());
    await s.carregar();
    expect(s.premium, isFalse);
    expect(s.credencial('coach'), isNull);
    expect(s.credencial('nutricao'), isNull);
    s.registrarCompra(const Compra(produtoMonteSuaNutricao, 'tok-nutri-123'));
    expect(s.liberado(produtoMonteSuaNutricao), isTrue);
    expect(s.liberado(produtoMonteSeuTreino), isFalse);
    expect(s.credencial('nutricao'), 'Play monte_sua_nutricao tok-nutri-123');
    expect(s.credencial('coach'), isNull);
    expect(s.credencial('foto'), isNull);
  });

  test('premium libera tudo e manda o token da assinatura; código de acesso tem prioridade', () async {
    // Os tokens das compras ficam no cofre (fora do backup do Android), não no repositório.
    final repo = _RepoMemoria(), cofre = Cofre.memoria(), s = Diario(repo, cofre: cofre);
    await s.carregar();
    s.registrarCompra(const Compra(produtoPremium, 'tok-premium-abc'));
    expect(s.premium, isTrue);
    expect(s.liberado(produtoMonteSeuTreino), isTrue);
    expect(s.liberado(produtoMonteSuaNutricao), isTrue);
    expect(s.credencial('coach'), 'Play realfy_premium tok-premium-abc');
    expect(s.credencial('nutricao'), 'Play realfy_premium tok-premium-abc');

    // salvo no celular
    final s2 = Diario(repo, cofre: cofre);
    await s2.carregar();
    expect(s2.credencial('foto'), 'Play realfy_premium tok-premium-abc');
    expect(repo.cfg.values.any((v) => v.contains('tok-premium-abc')), isFalse);

    s2.setCodigoCoach('segredo');
    expect(s2.credencial('coach'), 'Bearer segredo');
  });

  test('sincronizar com a Play: assinatura vencida sai, liberação de teste fica', () async {
    final s = Diario(_RepoMemoria());
    await s.carregar();
    s.registrarCompra(const Compra(produtoMonteSeuTreino, '')); // modo de teste
    s.registrarCompra(const Compra(produtoPremium, 'tok-velho'));
    s.sincronizarCompras([const Compra(produtoMonteSuaNutricao, 'tok-n')]);
    expect(s.compras, {produtoMonteSeuTreino, produtoMonteSuaNutricao});
    expect(s.premium, isFalse);
    expect(s.tokens, {produtoMonteSuaNutricao: 'tok-n'});
    // renovou: volta
    s.sincronizarCompras([const Compra(produtoPremium, 'tok-novo'), const Compra(produtoMonteSuaNutricao, 'tok-n')]);
    expect(s.credencial('coach'), 'Play realfy_premium tok-novo');
  });

  test('plano da IA: contas pela TACO, medida caseira e lista de compras', () {
    final p = PlanoNutricao.fromJson({
      'resumo': 'Bate as metas.',
      'refeicoes': [
        {
          'nome': 'Almoço',
          'horario': '12:30',
          'itens': [
            {'nome': 'arroz', 'taco_id': 3, 'gramas': 200, 'medida': '6 colheres de sopa', 'kcal100': 0, 'prot100': 0, 'carb100': 0, 'gord100': 0},
            {'nome': 'Frango temperado', 'taco_id': 0, 'gramas': 100, 'medida': '1 filé', 'kcal100': 160, 'prot100': 30, 'carb100': 0, 'gord100': 4},
          ],
        },
        {'nome': 'Vazia', 'itens': []},
      ],
      'trocas': ['150 g de frango = 4 ovos', ''],
      'lista_compras': [
        {'item': 'Ovos', 'quantidade': '30 unidades'},
        {'item': '', 'quantidade': 'x'},
      ],
      'dicas': ['Cozinhe o arroz da semana no domingo.'],
      'obs': '',
    });
    expect(p.refeicoes, hasLength(1));
    final almoco = p.refeicoes.single;
    expect(almoco.itens.first.medida, '6 colheres de sopa');
    expect(almoco.itens.first.item.por100.kcal, 128); // da TACO, não da IA
    expect(p.total.kcal, closeTo(256 + 160, .5));
    expect(p.total.prot, closeTo(5 + 30, .5));
    expect(p.trocas, ['150 g de frango = 4 ovos']);
    expect(p.listaComprasTexto, contains('- Ovos: 30 unidades'));
  });

  test('metas e perfil enviados à IA vêm da avaliação, sem nome', () {
    final r = prescrever(_perfil);
    final m = metasNutricao(r);
    expect(m['kcal'], r.kcal);
    expect(m['prot'], ((r.protMin + r.protMax) / 2).round());
    expect(perfilNutricao(_perfil), 'homem, 27 anos, 80 kg, 180 cm, treina 3x por semana, trabalha sentado');
  });

  testWidgets('código de acesso só vale depois de o servidor confirmar', (t) async {
    final s = Diario(_RepoMemoria());
    await s.carregar();
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    Future<void> tentar(String codigo, bool? resposta) async {
      final f = pedirCodigoAcesso(ctx, s, conferir: (_) async => resposta);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), codigo);
      await t.tap(find.text('Salvar'));
      await t.pumpAndSettle();
      await f;
    }

    await tentar('chute', false);
    expect(s.premium, isFalse);
    expect(s.liberado(produtoMonteSeuTreino), isFalse);
    expect(find.text('Código de acesso errado.'), findsOneWidget);
    await tentar('qualquer', null); // sem internet: não salva
    expect(s.acessoDono, isFalse);
  });

  testWidgets('tela do Premium em modo de teste: avulsa libera sem cobrar; premium pede código', (t) async {
    t.view.physicalSize = const Size(1080, 3600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = Diario(_RepoMemoria());
    await s.carregar();
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: TelaPremium(s: s),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Tenho um código de acesso'), findsOneWidget);
    await t.tap(find.text('Liberar (teste, sem cobrança)').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Liberar'));
    await t.pumpAndSettle();
    expect(s.liberado(produtoMonteSuaNutricao), isTrue);
    expect(s.premium, isFalse);

    await t.tap(find.text('Tenho um código de acesso'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'meu-codigo');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    // Nos testes não há servidor para conferir o código: não libera.
    expect(s.premium, isFalse);
    expect(find.textContaining('Não consegui conferir o código'), findsOneWidget);
  });

  testWidgets('Monte sua nutrição mostra o plano salvo e registra a refeição no dia', (t) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final s = Diario(_RepoMemoria());
    await s.carregar();
    s.setPerfil(_perfil);
    s.setPlanoNutricao({
      'resumo': 'ok',
      'refeicoes': [
        {
          'nome': 'Café da manhã',
          'horario': '7:00',
          'itens': [
            {'nome': 'ovo', 'taco_id': 0, 'gramas': 100, 'medida': '2 unidades', 'kcal100': 150, 'prot100': 13, 'carb100': 1, 'gord100': 10},
          ],
        },
      ],
      'trocas': [],
      'lista_compras': [],
      'dicas': [],
      'obs': '',
    });
    s.setCodigoCoach('x');
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: TelaMonteNutricao(s: s, k: '2026-12-07'),
      ),
    );
    await t.pumpAndSettle();
    // O plano salvo abre mesmo sem servidor (nos testes não há COACH_URL); gerar/ajustar ficam desligados.
    expect(find.text('Café da manhã'), findsOneWidget);
    expect(find.text('2 unidades · 100 g'), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Pedir um ajuste')).onPressed, isNull);
    await t.tap(find.text('Comi isso hoje'));
    await t.pumpAndSettle();
    final r = s.dia('2026-12-07').refeicoes.single;
    expect(r.desc, 'Café da manhã');
    expect(r.hora, '07:00');
    expect(r.prot, 13);
  });
}
