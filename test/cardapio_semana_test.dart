import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/alimentos.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/logic/cardapio_semana.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/screens/cardapio_semana.dart';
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
  setUpAll(() async {
    Alimentos.usar(jsonDecode(File('assets/taco.json').readAsStringSync()) as List);
    await Plano.carregar();
  });

  test('orçamento folgado: bate a proteína e as calorias', () {
    final c = montarCardapio(protMeta: 145, kcalMeta: 2700, prefs: PrefsCardapio(orcamento: 300));
    for (final l in c.avisos) {
      // ignore: avoid_print
      print(l);
    }
    // ignore: avoid_print
    print(c.texto);
    expect(c.cabe, isTrue);
    expect(c.reduzido, isFalse);
    expect(c.dia.prot, greaterThanOrEqualTo(140));
    expect(c.dia.kcal, closeTo(2700, 250));
    expect(c.refeicoes.map((r) => r.nome), ['Café da manhã', 'Almoço', 'Lanche', 'Jantar']);
    final ovos = c.compras.firstWhere((l) => l.item.id == 'ovo-cozido');
    expect(ovos.precisa, 21); // 3 por dia
    expect(ovos.embalagens, 1);
    expect(ovos.custo, 20);
  });

  test('orçamento apertado: usa a proteína mais barata e, se precisar, baixa a meta e avisa', () {
    final c = montarCardapio(protMeta: 145, kcalMeta: 2700, prefs: PrefsCardapio(orcamento: 100));
    // ignore: avoid_print
    print(c.texto);
    // ignore: avoid_print
    print(c.avisos);
    expect(c.total, lessThanOrEqualTo(100));
    expect(c.reduzido, isTrue);
    expect(c.custoCheio, greaterThan(100));
    expect(c.avisos.first, contains('custaria'));
    expect(c.dia.prot, lessThan(145));
  });

  test('preço do mercado da pessoa muda o total; itens fora não entram', () {
    final base = montarCardapio(protMeta: 130, kcalMeta: 2400, prefs: PrefsCardapio(orcamento: 500));
    final caro = montarCardapio(protMeta: 130, kcalMeta: 2400, prefs: PrefsCardapio(orcamento: 500, precos: {'arroz': 12}));
    final arroz = base.compras.firstWhere((l) => l.item.id == 'arroz').embalagens;
    expect(caro.total - base.total, closeTo(arroz * 6, .001));
    final semLeite = montarCardapio(protMeta: 130, kcalMeta: 2400, prefs: PrefsCardapio(orcamento: 500, fora: {'leite', 'feijao-carioca'}));
    expect(semLeite.compras.any((l) => l.item.id == 'leite' || l.item.id == 'feijao-carioca'), isFalse);
    expect(semLeite.dia.prot, greaterThanOrEqualTo(125));
  });

  test('sem ovo nem frango avisa que não bate a proteína', () {
    final c = montarCardapio(protMeta: 130, kcalMeta: 2400, prefs: PrefsCardapio(orcamento: 500, fora: {'ovo-cozido', 'frango-passarinho'}));
    expect(c.avisos.join(), contains('não dá para bater a proteína'));
  });

  test('preferências salvam e voltam iguais', () {
    final p = PrefsCardapio(orcamento: 85.5, fora: {'leite'}, precos: {'ovo-cozido': 22.9});
    final v = PrefsCardapio.fromJson(jsonDecode(jsonEncode(p.toJson())));
    expect(v.orcamento, 85.5);
    expect(v.fora, {'leite'});
    expect(v.preco(mercadoPadrao.first), 22.9);
    expect(reais(1234.5), 'R\$ 1234,50');
  });

  testWidgets('tela mostra total, refeições e lista; tirar um item salva e some da lista', (t) async {
    final repo = _RepoMemoria();
    final s = Diario(repo);
    await s.carregar();
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: TelaCardapioSemana(s: s),
      ),
    );
    await t.pump();
    expect(find.text('COMPRA DA SEMANA'), findsOneWidget);
    expect(find.text('Café da manhã'), findsOneWidget);
    final chip = find.widgetWithText(FilterChip, 'Leite integral');
    await t.scrollUntilVisible(
      chip,
      300,
      scrollable: find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first,
    );
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilterChip, 'Leite integral'));
    await t.pump();
    expect(s.prefsCardapio.fora, {'leite'});
    expect(repo.cfg['cardapio'], contains('leite'));
    expect(find.widgetWithText(ListTile, 'Leite integral'), findsNothing);
  });
}
