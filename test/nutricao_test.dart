import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/data/alimentos.dart';
import 'package:realfy/logic/nutricao.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/servicos/coach_foto.dart';
import 'package:realfy/servicos/open_food_facts.dart';

void main() {
  setUpAll(() => Alimentos.usar(jsonDecode(File('assets/taco.json').readAsStringSync()) as List));

  test('TACO embutida com valores conferidos', () {
    expect(Alimentos.todosTaco.length, greaterThan(500));
    final arroz = Alimentos.porId('taco:3')!;
    expect(arroz.nome, 'Arroz, tipo 1, cozido');
    expect(arroz.por100.kcal, 128);
    expect(arroz.por100.prot, 2.5);
    expect(Alimentos.porId('ovo-cozido')!.por100.prot, 13.3);
  });

  test('lista rápida começa pelos combinados e os mais usados sobem', () {
    final ini = Alimentos.rapidos(const {}).take(8).map((a) => a.id).toList();
    expect(ini, ['arroz', 'frango-passarinho', 'ovo-cozido', 'banana-prata', 'cenoura', 'aveia', 'leite', 'pao-de-queijo']);
    final usado = Alimentos.rapidos(const {'feijao-carioca': 5, 'ovo-cozido': 2});
    expect(usado.first.id, 'feijao-carioca');
    expect(usado[1].id, 'ovo-cozido');
  });

  test('busca ignora acento e acha na TACO inteira', () {
    expect(Alimentos.buscar('feijao').map((a) => a.nome), contains('Feijão carioca cozido'));
    expect(Alimentos.buscar('macarrao').isNotEmpty, isTrue);
    expect(Alimentos.buscar('   '), isEmpty);
  });

  test('medida caseira vira gramas e macros', () {
    final ovo = Alimentos.porId('ovo-cozido')!;
    final i = ItemRefeicao(alimentoId: ovo.id, nome: ovo.nome, fonte: ovo.fonte, por100: ovo.por100, gramas: 150, medida: 'unidade', qtd: 3);
    expect(i.total.prot, closeTo(19.95, .01));
    expect(i.total.kcal, closeTo(219, .01));
    expect(i.quantidadeTxt, '3 unidade · 150 g');
  });

  test('refeição de itens soma, salva e volta igual (e antigas continuam lendo)', () {
    final arroz = Alimentos.porId('arroz')!, frango = Alimentos.porId('frango-passarinho')!;
    final r = Refeicao.deItens(
      id: 'x',
      hora: '12:30',
      itens: [
        ItemRefeicao(alimentoId: arroz.id, nome: arroz.nome, fonte: 'TACO', por100: arroz.por100, gramas: 150),
        ItemRefeicao(alimentoId: frango.id, nome: frango.nome, fonte: 'TACO', por100: frango.por100, gramas: 150),
      ],
      fotos: ['a.jpg', 'b.jpg'],
      modo: 'lista',
    );
    expect(r.prot, 47); // 3,75 + 42,75
    expect(r.desc, 'Arroz branco cozido, Frango a passarinho (airfryer)');
    final volta = Refeicao.fromJson(jsonDecode(jsonEncode(r.toJson())));
    expect(volta.itens.length, 2);
    expect(volta.fotos, ['a.jpg', 'b.jpg']);
    expect(volta.kcal, closeTo(r.kcal!, .1));
    final antiga = Refeicao.fromJson({'id': '1', 'hora': '08:00', 'desc': 'ovos', 'prot': 18});
    expect(antiga.itens, isEmpty);
    expect(antiga.kcal, isNull);
    final d = Dia('2026-12-07')..refeicoes = [r, antiga];
    expect(d.macros.prot, 65);
    expect(d.macros.kcal, closeTo(r.kcal!, .1));
  });

  test('mais usados contam os últimos 60 dias', () {
    ItemRefeicao it(String id) => ItemRefeicao(alimentoId: id, nome: id, fonte: 'TACO', por100: Macros.zero, gramas: 100);
    final dias = {
      '2026-12-06': Dia('2026-12-06')
        ..refeicoes = [
          Refeicao.deItens(id: 'a', hora: '1', itens: [it('arroz'), it('ovo-cozido')]),
        ],
      '2026-12-05': Dia('2026-12-05')
        ..refeicoes = [
          Refeicao.deItens(id: 'b', hora: '1', itens: [it('arroz')]),
        ],
      '2026-08-01': Dia('2026-08-01')
        ..refeicoes = [
          Refeicao.deItens(id: 'c', hora: '1', itens: [it('aveia')]),
        ],
    };
    expect(usosAlimentos(dias, '2026-12-07'), {'arroz': 2, 'ovo-cozido': 1});
  });

  test('textos da barra de meta', () {
    expect(faltaProteina(100, 130), 'Faltam 30 g de proteína');
    expect(faltaProteina(140, 130), 'Meta de proteína batida');
    expect(faltaKcal(2000, 2500), 'Faltam 500 kcal');
    expect(faltaKcal(2600, 2500), 'Calorias do dia batidas');
    expect(faltaKcal(2900, 2500), '400 kcal acima da meta');
  });

  test('Open Food Facts: converte o produto e ignora quando não acha', () {
    final a = OpenFoodFacts.deJson('7891000100103', {
      'status': 1,
      'product': {
        'product_name': 'Achocolatado',
        'brands': 'Marca, Outra',
        'serving_quantity': 20,
        'nutriments': {'energy-kcal_100g': 380, 'proteins_100g': 5, 'carbohydrates_100g': 80, 'fat_100g': 3},
      },
    })!;
    expect(a.id, 'off:7891000100103');
    expect(a.nome, 'Achocolatado · Marca');
    expect(a.por100.kcal, 380);
    expect(a.medidas.single.gramas, 20);
    expect(OpenFoodFacts.deJson('1', {'status': 0}), isNull);
  });

  test('IA: alimento da TACO usa a tabela; o resto fica como estimativa', () {
    final itens = CoachFoto.itensDaResposta({
      'itens': [
        {'nome': 'arroz', 'taco_id': 3, 'gramas': 120, 'kcal100': 0, 'prot100': 0, 'carb100': 0, 'gord100': 0},
        {'nome': 'Strogonoff', 'taco_id': 0, 'gramas': 150, 'kcal100': 160, 'prot100': 12, 'carb100': 5, 'gord100': 10},
        {'nome': 'nada', 'taco_id': 0, 'gramas': 0},
        {'nome': 'Coisa', 'taco_id': 99999, 'gramas': 50, 'kcal100': 0, 'prot100': 0, 'carb100': 0, 'gord100': 0},
      ],
    });
    expect(itens.length, 3);
    expect(itens[2].nome, contains('sem valores'));
    expect(itens[0].alimentoId, 'arroz');
    expect(itens[0].nome, 'Arroz branco cozido');
    expect(itens[0].por100.kcal, 128);
    expect(itens[1].fonte, 'IA (estimativa)');
    expect(itens[1].total.prot, closeTo(18, .01));
  });
}
