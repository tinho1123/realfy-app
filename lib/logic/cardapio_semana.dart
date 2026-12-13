import 'dart:math' as math;

import '../data/alimentos.dart';
import 'nutricao.dart';
import '../l10n/tr.dart';

/// Um item do mercado: como se compra (embalagem) e quanto rende de comida pronta.
class ItemMercado {
  /// Id do alimento na lista rápida (lib/data/alimentos.dart), de onde vêm os valores da TACO.
  final String id;
  final String nome, embalagem;

  /// Tamanho da embalagem na unidade de compra (gramas, ml ou unidades).
  final double qtdEmbalagem;

  /// Gramas de comida pronta (cozida, sem casca/osso) por unidade de compra. Ovo: gramas por ovo.
  final double rendimento;
  final bool porUnidade;

  /// Vendido a granel: a lista mostra o peso, sem arredondar para a embalagem.
  final bool granel;
  const ItemMercado(this.id, this.nome, this.embalagem, this.qtdEmbalagem, this.rendimento, {this.porUnidade = false, this.granel = false});
}

/// Itens simples e baratos que entram no cardápio (a pessoa pode tirar os que não quer).
/// Rendimentos aproximados: arroz cru vira ~2,8x cozido (TACO: 358 → 128 kcal), feijão ~2,5x,
/// frango a passarinho com osso dá ~55% de carne assada, banana ~65% sem casca, cenoura ~90% descascada.
List<ItemMercado> get mercadoPadrao => <ItemMercado>[
  ItemMercado('ovo-cozido', tr('Ovos'), tr('bandeja com 30'), 30, 50, porUnidade: true),
  ItemMercado('frango-passarinho', tr('Frango a passarinho'), tr('pacote de 1 kg'), 1000, .55),
  ItemMercado('arroz', tr('Arroz'), tr('pacote de 1 kg'), 1000, 2.8),
  ItemMercado('feijao-carioca', tr('Feijão carioca'), tr('pacote de 1 kg'), 1000, 2.5),
  ItemMercado('banana-prata', tr('Banana prata'), tr('1 kg'), 1000, .65, granel: true),
  ItemMercado('cenoura', tr('Cenoura'), tr('1 kg'), 1000, .9, granel: true),
  ItemMercado('aveia', tr('Aveia em flocos'), tr('pacote de 170 g'), 170, 1),
  ItemMercado('leite', tr('Leite integral'), tr('caixa de 1 L'), 1000, 1),
];

/// O que a pessoa escolheu: itens que não quer no cardápio.
class PrefsCardapio {
  Set<String> fora;
  PrefsCardapio({Set<String>? fora}) : fora = fora ?? {};

  bool usa(String id) => !fora.contains(id);

  factory PrefsCardapio.fromJson(Map j) => PrefsCardapio(fora: {for (final x in (j['fora'] is List ? j['fora'] as List : const [])) '$x'});

  Map<String, dynamic> toJson() => {'fora': fora.toList()};
}

class ItemCardapio {
  final String id, nome, medida;
  final double gramas;
  final Macros macros;
  const ItemCardapio(this.id, this.nome, this.gramas, this.medida, this.macros);
}

class RefeicaoCardapio {
  final String nome;
  final List<ItemCardapio> itens;
  const RefeicaoCardapio(this.nome, this.itens);
  Macros get total => itens.fold(Macros.zero, (a, i) => a + i.macros);
}

class LinhaCompra {
  final ItemMercado item;

  /// Quanto precisa na semana (unidade de compra) e quantas embalagens.
  final double precisa;
  final int embalagens;
  const LinhaCompra(this.item, this.precisa, this.embalagens);

  String get quantidadeTxt {
    if (item.granel) return '~${_peso(precisa)}';
    final n = embalagens == 1 ? '1 ${item.embalagem}' : '$embalagens × ${item.embalagem}';
    return tr('{0} (usa ~{1})', [n, item.porUnidade ? '${precisa.ceil()} ovos' : _peso(precisa)]);
  }
}

String _peso(double g) => g >= 1000 ? '${fmtQtd((g / 100).ceil() / 10)} kg' : '${(g / 10).ceil() * 10} g';

/// Cardápio de um dia (repete na semana toda, para facilitar a compra e o preparo) e a lista de compras da semana.
class CardapioSemana {
  final List<RefeicaoCardapio> refeicoes;
  final List<LinhaCompra> compras;
  final int protMeta, kcalMeta;
  final List<String> avisos;
  const CardapioSemana({required this.refeicoes, required this.compras, required this.protMeta, required this.kcalMeta, required this.avisos});

  Macros get dia => refeicoes.fold(Macros.zero, (a, r) => a + r.total);

  String get texto => [
    tr('Cardápio da semana (Realfy) — repetir todo dia'),
    for (final r in refeicoes) '${r.nome}: ${r.itens.map((i) => '${i.nome} (${i.medida})').join(', ')}',
    tr('Por dia: ~{0} g de proteína, ~{1} kcal', [dia.prot.round(), dia.kcal.round()]),
    '',
    tr('Lista de compras (7 dias)'),
    for (final l in compras) '- ${l.item.nome}: ${l.quantidadeTxt}',
  ].join('\n');
}

const _ovoMaxDia = 6, _frangoMaxDia = 350.0, _arrozMinDia = 100.0, _arrozMaxDia = 800.0;

/// Monta o cardápio por regras (sem IA): base fixa simples, proteína principal (3 ovos no café
/// e o resto de frango, ou só ovos se tirar o frango) até bater a meta e arroz para completar as calorias.
CardapioSemana montarCardapio({required int protMeta, required int kcalMeta, required PrefsCardapio prefs}) {
  final prot = protMeta, kcal = kcalMeta;
  Macros m(String id, double g) => (Alimentos.porId(id)?.por100 ?? Macros.zero).vezes(g / 100);
  final usa = prefs.usa;

  // Base fixa (por dia).
  final base = <String, double>{
    if (usa('banana-prata')) 'banana-prata': 120,
    if (usa('feijao-carioca')) 'feijao-carioca': 80,
    if (usa('cenoura')) 'cenoura': 160,
    if (usa('leite')) 'leite': 200,
    if (usa('aveia')) 'aveia': 30,
  };
  final baseMacros = base.entries.fold(Macros.zero, (a, e) => a + m(e.key, e.value));
  final temOvo = usa('ovo-cozido'), temFrango = usa('frango-passarinho'), temArroz = usa('arroz');

  var ovos = 0, frango = 0.0, arroz = temArroz ? 300.0 : 0.0;
  for (var volta = 0; volta < 4; volta++) {
    var falta = prot - baseMacros.prot - m('arroz', arroz).prot;
    ovos = 0;
    frango = 0;
    if (temOvo) {
      final limite = temFrango ? 3 : _ovoMaxDia;
      ovos = math.min(limite, math.max(0, (falta / m('ovo-cozido', 50).prot).ceil()));
      falta -= m('ovo-cozido', ovos * 50.0).prot;
    }
    if (temFrango && falta > 0) {
      frango = math.min(_frangoMaxDia, (falta / m('frango-passarinho', 1).prot / 10).ceil() * 10.0);
      falta -= m('frango-passarinho', frango).prot;
    }
    if (temOvo && falta > 0 && ovos < _ovoMaxDia) {
      final mais = math.min(_ovoMaxDia - ovos, (falta / m('ovo-cozido', 50).prot).ceil());
      ovos += mais;
    }
    if (temArroz) {
      final resto = kcal - baseMacros.kcal - m('ovo-cozido', ovos * 50.0).kcal - m('frango-passarinho', frango).kcal;
      arroz = ((resto / m('arroz', 1).kcal) / 20).round() * 20.0;
      arroz = arroz.clamp(_arrozMinDia, _arrozMaxDia);
    }
  }

  // Calorias ainda curtas com o arroz no máximo: reforça o lanche (aveia e banana) e põe feijão no jantar.
  final aveiaBase = base['aveia'] ?? 0, temBanana = base.containsKey('banana-prata');
  var aveia = aveiaBase, bananaExtra = false, feijaoJanta = false;
  double kcalDia() =>
      baseMacros.kcal +
      m('ovo-cozido', ovos * 50.0).kcal +
      m('frango-passarinho', frango).kcal +
      m('arroz', arroz).kcal +
      m('aveia', aveia - aveiaBase).kcal +
      (bananaExtra ? m('banana-prata', 60).kcal : 0) +
      (feijaoJanta ? m('feijao-carioca', 80).kcal : 0);
  if (kcalDia() < kcal - 150 && aveia > 0) aveia = 60;
  if (kcalDia() < kcal - 150 && temBanana) bananaExtra = true;
  if (kcalDia() < kcal - 150 && base.containsKey('feijao-carioca')) feijaoJanta = true;

  ItemCardapio item(String id, double g, String medida) => ItemCardapio(id, Alimentos.porId(id)?.nome ?? id, g, medida, m(id, g));
  String colheres(double g) => tr('{0} colheres de servir · {1} g', [fmtQtd((g / 45 * 2).round() / 2), g.round()]);
  final ovosCafe = math.min(ovos, 3), ovosJanta = ovos - ovosCafe;
  final frangoAlmoco = (frango / 2 / 10).ceil() * 10.0, frangoJanta = frango - frangoAlmoco;
  final arrozAlmoco = (arroz / 2 / 10).round() * 10.0, arrozJanta = arroz - arrozAlmoco;
  String pedacos(double g) => tr('{0} g · ~{1} pedaços', [g.round(), (g / 25).round()]);

  final refeicoes = [
    RefeicaoCardapio(tr('Café da manhã'), [
      if (ovosCafe > 0) item('ovo-cozido', ovosCafe * 50.0, ovosCafe == 1 ? tr('1 unidade') : '$ovosCafe unidades'),
      if (base.containsKey('banana-prata')) item('banana-prata', 60, tr('1 unidade')),
    ]),
    RefeicaoCardapio(tr('Almoço'), [
      if (arrozAlmoco > 0) item('arroz', arrozAlmoco, colheres(arrozAlmoco)),
      if (base.containsKey('feijao-carioca')) item('feijao-carioca', 80, tr('1 concha média')),
      if (frangoAlmoco > 0) item('frango-passarinho', frangoAlmoco, pedacos(frangoAlmoco)),
      if (base.containsKey('cenoura')) item('cenoura', 80, tr('1 unidade média')),
    ]),
    RefeicaoCardapio(tr('Lanche'), [
      if (base.containsKey('leite')) item('leite', 200, tr('1 copo de 200 ml')),
      if (aveia > 0) item('aveia', aveia, tr('{0} colheres de sopa', [(aveia / 15).round()])),
      if (temBanana) item('banana-prata', bananaExtra ? 120 : 60, bananaExtra ? tr('2 unidades') : tr('1 unidade')),
    ]),
    RefeicaoCardapio(tr('Jantar'), [
      if (arrozJanta > 0) item('arroz', arrozJanta, colheres(arrozJanta)),
      if (feijaoJanta) item('feijao-carioca', 80, tr('1 concha média')),
      if (frangoJanta > 0) item('frango-passarinho', frangoJanta, pedacos(frangoJanta)),
      if (ovosJanta > 0) item('ovo-cozido', ovosJanta * 50.0, ovosJanta == 1 ? tr('1 ovo') : tr('{0} unidades, mexidos ou cozidos', [ovosJanta])),
      if (base.containsKey('cenoura')) item('cenoura', 80, tr('1 unidade média')),
    ]),
  ]..removeWhere((r) => r.itens.isEmpty);

  // Lista de compras da semana.
  final porDia = <String, double>{};
  for (final r in refeicoes) {
    for (final i in r.itens) {
      porDia[i.id] = (porDia[i.id] ?? 0) + i.gramas;
    }
  }
  final compras = <LinhaCompra>[];
  for (final mi in mercadoPadrao) {
    final g = porDia[mi.id];
    if (g == null || g <= 0) continue;
    final precisa = g * 7 / mi.rendimento;
    compras.add(LinhaCompra(mi, precisa, mi.granel ? 0 : (precisa / mi.qtdEmbalagem - 1e-9).ceil()));
  }

  final c = CardapioSemana(refeicoes: refeicoes, compras: compras, protMeta: prot, kcalMeta: kcal, avisos: []);
  final d = c.dia;
  if (d.prot < prot - 5) {
    c.avisos.add(tr('Com os itens escolhidos não dá para bater a proteína (fica em ~{0} g). Coloque ovos ou frango de volta.', [d.prot.round()]));
  }
  if (d.kcal < kcal - 150) c.avisos.add(tr('Faltam ~{0} kcal por dia: some mais arroz, banana ou aveia.', [(kcal - d.kcal).round()]));
  if (d.kcal > kcal + 200) c.avisos.add(tr('Passa ~{0} kcal da meta: diminua o arroz.', [(d.kcal - kcal).round()]));
  return c;
}
