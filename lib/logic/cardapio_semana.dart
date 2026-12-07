import 'dart:math' as math;

import '../data/alimentos.dart';
import 'nutricao.dart';

/// Um item do mercado: como se compra (embalagem e preço) e quanto rende de comida pronta.
class ItemMercado {
  /// Id do alimento na lista rápida (lib/data/alimentos.dart), de onde vêm os valores da TACO.
  final String id;
  final String nome, embalagem;

  /// Tamanho da embalagem na unidade de compra (gramas, ml ou unidades) e preço de referência.
  final double qtdEmbalagem, preco;

  /// Gramas de comida pronta (cozida, sem casca/osso) por unidade de compra. Ovo: gramas por ovo.
  final double rendimento;
  final bool porUnidade;

  /// Vendido a granel (preço por kg): paga só o que usa, sem arredondar para a embalagem.
  final bool granel;

  /// Preço tirado de uma compra real (Assaí pelo iFood, nov/2026). Os outros são estimativas.
  final bool precoConferido;
  const ItemMercado(
    this.id,
    this.nome,
    this.embalagem,
    this.qtdEmbalagem,
    this.preco,
    this.rendimento, {
    this.porUnidade = false,
    this.granel = false,
    this.precoConferido = false,
  });

  /// Quanto custa 1 g de proteína deste item (para o modo econômico).
  double custoProteina(double precoEmbalagem, Macros por100) {
    final prot = qtdEmbalagem * rendimento * por100.prot / 100;
    return prot <= 0 ? double.infinity : precoEmbalagem / prot;
  }
}

/// Itens baratos que entram no cardápio. A pessoa pode tirar itens e trocar os preços pelos do mercado dela.
/// Rendimentos aproximados: arroz cru vira ~2,8x cozido (TACO: 358 → 128 kcal), feijão ~2,5x,
/// frango a passarinho com osso dá ~55% de carne assada, banana ~65% sem casca, cenoura ~90% descascada.
const mercadoPadrao = <ItemMercado>[
  ItemMercado('ovo-cozido', 'Ovos', 'bandeja com 30', 30, 20, 50, porUnidade: true, precoConferido: true),
  ItemMercado('frango-passarinho', 'Frango a passarinho', 'pacote de 1 kg', 1000, 18.79, .55, precoConferido: true),
  ItemMercado('arroz', 'Arroz', 'pacote de 1 kg', 1000, 6, 2.8),
  ItemMercado('feijao-carioca', 'Feijão carioca', 'pacote de 1 kg', 1000, 7.5, 2.5),
  ItemMercado('banana-prata', 'Banana prata', '1 kg', 1000, 6, .65, granel: true),
  ItemMercado('cenoura', 'Cenoura', '1 kg', 1000, 3.71, .9, granel: true, precoConferido: true),
  ItemMercado('aveia', 'Aveia em flocos', 'pacote de 170 g', 170, 4, 1),
  ItemMercado('leite', 'Leite integral', 'caixa de 1 L', 1000, 5, 1),
];

ItemMercado? itemMercado(String id) => mercadoPadrao.where((m) => m.id == id).firstOrNull;

/// O que a pessoa escolheu: orçamento da semana, itens que não quer e preços do mercado dela.
class PrefsCardapio {
  double orcamento;
  Set<String> fora;
  Map<String, double> precos;
  PrefsCardapio({this.orcamento = 100, Set<String>? fora, Map<String, double>? precos}) : fora = fora ?? {}, precos = precos ?? {};

  double preco(ItemMercado m) => precos[m.id] ?? m.preco;
  bool usa(String id) => !fora.contains(id);

  factory PrefsCardapio.fromJson(Map j) => PrefsCardapio(
    orcamento: (j['orcamento'] as num?)?.toDouble() ?? 100,
    fora: {for (final x in (j['fora'] is List ? j['fora'] as List : const [])) '$x'},
    precos: {
      if (j['precos'] is Map)
        for (final e in (j['precos'] as Map).entries)
          if (e.value is num) '${e.key}': (e.value as num).toDouble(),
    },
  );

  Map<String, dynamic> toJson() => {'orcamento': orcamento, 'fora': fora.toList(), 'precos': precos};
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

  /// Quanto precisa na semana (unidade de compra), quantas embalagens e quanto custa.
  final double precisa;
  final int embalagens;
  final double custo;
  const LinhaCompra(this.item, this.precisa, this.embalagens, this.custo);

  String get quantidadeTxt {
    if (item.granel) return '~${_peso(precisa)}';
    final n = embalagens == 1 ? '1 ${item.embalagem}' : '$embalagens × ${item.embalagem}';
    return '$n (usa ~${item.porUnidade ? '${precisa.ceil()} ovos' : _peso(precisa)})';
  }
}

String _peso(double g) => g >= 1000 ? '${fmtQtd((g / 100).ceil() / 10)} kg' : '${(g / 10).ceil() * 10} g';

/// Cardápio de um dia (repete na semana toda, para facilitar a compra e o preparo) e a lista de compras da semana.
class CardapioSemana {
  final List<RefeicaoCardapio> refeicoes;
  final List<LinhaCompra> compras;
  final int protMeta, kcalMeta;
  final double orcamento;

  /// Proteína reduzida para caber no orçamento (o cardápio cheio custaria [custoCheio]).
  final bool reduzido;
  final double custoCheio;
  final List<String> avisos;
  const CardapioSemana({
    required this.refeicoes,
    required this.compras,
    required this.protMeta,
    required this.kcalMeta,
    required this.orcamento,
    required this.reduzido,
    required this.custoCheio,
    required this.avisos,
  });

  Macros get dia => refeicoes.fold(Macros.zero, (a, r) => a + r.total);
  double get total => compras.fold(0.0, (a, l) => a + l.custo);
  bool get cabe => total <= orcamento + .005;

  String get texto => [
    'Cardápio da semana (Realfy) — repetir todo dia',
    for (final r in refeicoes) '${r.nome}: ${r.itens.map((i) => '${i.nome} (${i.medida})').join(', ')}',
    'Por dia: ~${dia.prot.round()} g de proteína, ~${dia.kcal.round()} kcal',
    '',
    'Lista de compras (7 dias) — total estimado ${reais(total)}',
    for (final l in compras) '- ${l.item.nome}: ${l.quantidadeTxt} — ${reais(l.custo)}',
  ].join('\n');
}

String reais(double v) {
  final c = (v * 100).round();
  return 'R\$ ${c ~/ 100},${(c % 100).toString().padLeft(2, '0')}';
}

const _ovoMaxDia = 6, _frangoMaxDia = 350.0, _arrozMinDia = 100.0, _arrozMaxDia = 800.0;

/// Monta o cardápio por regras (sem IA): base fixa barata, proteína principal (ovos e frango)
/// até bater a meta e arroz para completar as calorias. Se passar do orçamento, usa primeiro a
/// proteína mais barata e, se ainda não couber, baixa a proteína até caber (e avisa).
CardapioSemana montarCardapio({required int protMeta, required int kcalMeta, required PrefsCardapio prefs}) {
  final normal = _montar(protMeta, kcalMeta, prefs, economico: false);
  if (normal.cabe) return normal;
  final eco = _montar(protMeta, kcalMeta, prefs, economico: true);
  if (eco.cabe) return eco;
  final cheio = math.min(normal.total, eco.total);
  for (var p = protMeta - 5; p >= 40; p -= 5) {
    final opcoes = [
      for (final e in [false, true]) _montar(p, kcalMeta, prefs, economico: e, metaOriginal: protMeta, custoCheio: cheio),
    ].where((c) => c.cabe).toList()..sort((a, b) => b.dia.prot.compareTo(a.dia.prot));
    if (opcoes.isNotEmpty) return opcoes.first;
  }
  return _montar(40, kcalMeta, prefs, economico: true, metaOriginal: protMeta, custoCheio: cheio);
}

CardapioSemana _montar(int prot, int kcal, PrefsCardapio prefs, {required bool economico, int? metaOriginal, double? custoCheio}) {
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
    // Ordem das fontes: normal = 3 ovos no café e o resto de frango; econômico = a mais barata primeiro.
    final ovoBarato = economico && temOvo && temFrango && _custo('ovo-cozido', prefs) <= _custo('frango-passarinho', prefs);
    if (temOvo && (!economico || ovoBarato || !temFrango)) {
      final limite = economico || !temFrango ? _ovoMaxDia : 3;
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
  String colheres(double g) => '${fmtQtd((g / 45 * 2).round() / 2)} colheres de servir · ${g.round()} g';
  final ovosCafe = math.min(ovos, 3), ovosJanta = ovos - ovosCafe;
  final frangoAlmoco = (frango / 2 / 10).ceil() * 10.0, frangoJanta = frango - frangoAlmoco;
  final arrozAlmoco = (arroz / 2 / 10).round() * 10.0, arrozJanta = arroz - arrozAlmoco;
  String pedacos(double g) => '${g.round()} g · ~${(g / 25).round()} pedaços';

  final refeicoes = [
    RefeicaoCardapio('Café da manhã', [
      if (ovosCafe > 0) item('ovo-cozido', ovosCafe * 50.0, ovosCafe == 1 ? '1 unidade' : '$ovosCafe unidades'),
      if (base.containsKey('banana-prata')) item('banana-prata', 60, '1 unidade'),
    ]),
    RefeicaoCardapio('Almoço', [
      if (arrozAlmoco > 0) item('arroz', arrozAlmoco, colheres(arrozAlmoco)),
      if (base.containsKey('feijao-carioca')) item('feijao-carioca', 80, '1 concha média'),
      if (frangoAlmoco > 0) item('frango-passarinho', frangoAlmoco, pedacos(frangoAlmoco)),
      if (base.containsKey('cenoura')) item('cenoura', 80, '1 unidade média'),
    ]),
    RefeicaoCardapio('Lanche', [
      if (base.containsKey('leite')) item('leite', 200, '1 copo de 200 ml'),
      if (aveia > 0) item('aveia', aveia, '${(aveia / 15).round()} colheres de sopa'),
      if (temBanana) item('banana-prata', bananaExtra ? 120 : 60, bananaExtra ? '2 unidades' : '1 unidade'),
    ]),
    RefeicaoCardapio('Jantar', [
      if (arrozJanta > 0) item('arroz', arrozJanta, colheres(arrozJanta)),
      if (feijaoJanta) item('feijao-carioca', 80, '1 concha média'),
      if (frangoJanta > 0) item('frango-passarinho', frangoJanta, pedacos(frangoJanta)),
      if (ovosJanta > 0) item('ovo-cozido', ovosJanta * 50.0, ovosJanta == 1 ? '1 ovo' : '$ovosJanta unidades, mexidos ou cozidos'),
      if (base.containsKey('cenoura')) item('cenoura', 80, '1 unidade média'),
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
    if (mi.granel) {
      compras.add(LinhaCompra(mi, precisa, 0, precisa / mi.qtdEmbalagem * prefs.preco(mi)));
      continue;
    }
    final emb = (precisa / mi.qtdEmbalagem - 1e-9).ceil();
    compras.add(LinhaCompra(mi, precisa, emb, emb * prefs.preco(mi)));
  }

  final c = CardapioSemana(
    refeicoes: refeicoes,
    compras: compras,
    protMeta: metaOriginal ?? prot,
    kcalMeta: kcal,
    orcamento: prefs.orcamento,
    reduzido: metaOriginal != null,
    custoCheio: custoCheio ?? 0,
    avisos: [],
  );
  final d = c.dia;
  if (metaOriginal != null) {
    c.avisos.add(
      'O cardápio completo ($metaOriginal g de proteína) custaria ~${reais(custoCheio ?? 0)}. Com ${reais(prefs.orcamento)} dá para chegar a ~${d.prot.round()} g por dia.',
    );
  } else if (d.prot < prot - 5) {
    c.avisos.add('Com os itens escolhidos não dá para bater a proteína (fica em ~${d.prot.round()} g). Coloque ovos ou frango de volta.');
  }
  if (d.kcal < kcal - 150) c.avisos.add('Faltam ~${(kcal - d.kcal).round()} kcal por dia: some mais arroz, banana ou aveia.');
  if (d.kcal > kcal + 200) c.avisos.add('Passa ~${(d.kcal - kcal).round()} kcal da meta: diminua o arroz.');
  return c;
}

double _custo(String id, PrefsCardapio prefs) {
  final mi = itemMercado(id)!;
  return mi.custoProteina(prefs.preco(mi), Alimentos.porId(id)?.por100 ?? Macros.zero);
}
