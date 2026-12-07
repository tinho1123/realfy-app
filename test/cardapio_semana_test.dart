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

  test('bate a proteína e as calorias; lista de compras com embalagens', () {
    final c = montarCardapio(protMeta: 145, kcalMeta: 2700, prefs: PrefsCardapio());
    expect(c.dia.prot, greaterThanOrEqualTo(140));
    expect(c.dia.kcal, closeTo(2700, 250));
    expect(c.refeicoes.map((r) => r.nome), ['Café da manhã', 'Almoço', 'Lanche', 'Jantar']);
    final ovos = c.compras.firstWhere((l) => l.item.id == 'ovo-cozido');
    expect(ovos.precisa, 21); // 3 por dia
    expect(ovos.embalagens, 1);
    expect(ovos.quantidadeTxt, '1 bandeja com 30 (usa ~21 ovos)');
    final banana = c.compras.firstWhere((l) => l.item.id == 'banana-prata');
    expect(banana.quantidadeTxt, startsWith('~')); // a granel: só o peso
    expect(c.texto, isNot(contains('R\$')));
  });

  test('meta menor gera menos comida', () {
    final grande = montarCardapio(protMeta: 150, kcalMeta: 2800, prefs: PrefsCardapio());
    final menor = montarCardapio(protMeta: 110, kcalMeta: 1900, prefs: PrefsCardapio());
    expect(menor.dia.prot, lessThan(grande.dia.prot));
    expect(menor.dia.kcal, lessThan(grande.dia.kcal));
    expect(menor.dia.kcal, closeTo(1900, 250));
  });

  test('itens fora não entram; sem frango usa mais ovos', () {
    final semLeite = montarCardapio(protMeta: 130, kcalMeta: 2400, prefs: PrefsCardapio(fora: {'leite', 'feijao-carioca'}));
    expect(semLeite.compras.any((l) => l.item.id == 'leite' || l.item.id == 'feijao-carioca'), isFalse);
    expect(semLeite.dia.prot, greaterThanOrEqualTo(125));
    final semFrango = montarCardapio(protMeta: 100, kcalMeta: 2200, prefs: PrefsCardapio(fora: {'frango-passarinho'}));
    expect(semFrango.compras.firstWhere((l) => l.item.id == 'ovo-cozido').precisa, greaterThan(21));
  });

  test('sem ovo nem frango avisa que não bate a proteína', () {
    final c = montarCardapio(protMeta: 130, kcalMeta: 2400, prefs: PrefsCardapio(fora: {'ovo-cozido', 'frango-passarinho'}));
    expect(c.avisos.join(), contains('não dá para bater a proteína'));
  });

  test('preferências salvam e voltam iguais (e lê as antigas com preço)', () {
    final v = PrefsCardapio.fromJson(jsonDecode(jsonEncode(PrefsCardapio(fora: {'leite'}).toJson())));
    expect(v.fora, {'leite'});
    expect(
      PrefsCardapio.fromJson({
        'orcamento': 100,
        'fora': ['aveia'],
        'precos': {'arroz': 7},
      }).fora,
      {'aveia'},
    );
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
    expect(find.text('POR DIA'), findsOneWidget);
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
