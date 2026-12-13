import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../logic/nutricao.dart';
import '../l10n/tr.dart';

/// Uma medida caseira: "concha média" = 80 g.
class Medida {
  final String nome;
  final double gramas;
  const Medida(this.nome, this.gramas);
}

/// Um alimento com valores por 100 g (ou 100 ml).
class Alimento {
  /// "taco:3", "leite", "off:7891234567890", "ia:arroz-doce"...
  final String id;
  final String nome;

  /// De onde vêm os números: "TACO", "USDA", "Open Food Facts", "IA".
  final String fonte;

  /// Nome do alimento na tabela, quando o nome mostrado é um apelido.
  final String? base;
  final Macros por100;
  final List<Medida> medidas;
  const Alimento({required this.id, required this.nome, required this.fonte, required this.por100, this.base, this.medidas = const []});
}

/// Alimento da lista rápida: apelido, id na TACO e medidas caseiras aproximadas.
class _Rapido {
  final String chave, nome;
  final int taco;
  final List<Medida> medidas;
  const _Rapido(this.chave, this.nome, this.taco, this.medidas);
}

/// Lista rápida. A ordem é a inicial; depois os mais usados sobem.
/// As gramas das medidas caseiras são médias aproximadas (quem tem balança usa gramas).
List<_Rapido> get _rapidos => <_Rapido>[
  _Rapido('arroz', tr('Arroz branco cozido'), 3, [Medida(tr('colher de sopa cheia'), 25), Medida(tr('colher de servir'), 45)]),
  _Rapido('frango-passarinho', tr('Frango a passarinho (airfryer)'), 396, [Medida(tr('pedaço (só a carne)'), 25)]),
  _Rapido('ovo-cozido', tr('Ovo cozido'), 488, [Medida('unidade', 50)]),
  _Rapido('banana-prata', tr('Banana prata'), 182, [Medida(tr('unidade média'), 60)]),
  _Rapido('cenoura', tr('Cenoura crua'), 110, [Medida(tr('colher de sopa ralada'), 12), Medida(tr('unidade média'), 80)]),
  _Rapido('aveia', tr('Aveia em flocos'), 7, [Medida(tr('colher de sopa'), 15)]),
  // Leite: posição 7, mas os dados vêm da USDA (ver _leite).
  _Rapido('pao-de-queijo', tr('Pão de queijo'), 140, [Medida(tr('unidade média'), 40), Medida(tr('unidade pequena'), 15)]),
  _Rapido('ovo-frito', tr('Ovo frito'), 490, [Medida('unidade', 50)]),
  _Rapido('peito-frango', tr('Peito de frango grelhado'), 410, [Medida(tr('filé médio'), 100)]),
  _Rapido('feijao-carioca', tr('Feijão carioca cozido'), 561, [Medida(tr('concha média'), 80)]),
  _Rapido('feijao-preto', tr('Feijão preto cozido'), 567, [Medida(tr('concha média'), 80)]),
  _Rapido('cenoura-cozida', tr('Cenoura cozida'), 109, [Medida(tr('colher de sopa'), 25)]),
  _Rapido('banana-nanica', tr('Banana nanica'), 179, [Medida(tr('unidade média'), 90)]),
  _Rapido('pao-frances', tr('Pão francês'), 53, [Medida('unidade', 50)]),
  _Rapido('cafe', tr('Café sem açúcar'), 471, [Medida(tr('xícara (50 ml)'), 50), Medida(tr('copo (200 ml)'), 200)]),
  _Rapido('acucar', tr('Açúcar'), 494, [Medida(tr('colher de chá'), 5)]),
  _Rapido('azeite', tr('Azeite de oliva'), 260, [Medida(tr('colher de chá'), 4), Medida(tr('colher de sopa'), 13)]),
  _Rapido('batata-doce', tr('Batata-doce cozida'), 88, [Medida(tr('pedaço médio'), 100)]),
  _Rapido('batata', tr('Batata inglesa cozida'), 91, [Medida(tr('unidade média'), 130)]),
  _Rapido('mandioca', tr('Mandioca (aipim) cozida'), 129, [Medida(tr('pedaço médio'), 100)]),
  _Rapido('cuscuz', tr('Cuscuz de milho'), 533, [Medida(tr('pedaço médio'), 100)]),
  _Rapido('patinho', tr('Bife de patinho grelhado'), 377, [Medida(tr('bife médio'), 100)]),
  _Rapido('carne-moida', tr('Carne moída (acém) cozida'), 326, [Medida(tr('colher de sopa cheia'), 25)]),
  _Rapido('atum', tr('Atum em lata (óleo)'), 277, [Medida(tr('lata drenada'), 120), Medida(tr('colher de sopa'), 20)]),
  _Rapido('iogurte', tr('Iogurte natural'), 448, [Medida('pote', 170)]),
  _Rapido('queijo-minas', tr('Queijo minas frescal'), 461, [Medida(tr('fatia média'), 30)]),
  _Rapido('tomate', tr('Tomate'), 157, [Medida('rodela', 15), Medida(tr('unidade média'), 100)]),
  _Rapido('alface', tr('Alface crespa'), 78, [Medida('folha', 10)]),
  _Rapido('brocolis', tr('Brócolis cozido'), 100, [Medida('ramo', 20)]),
  _Rapido('maca', tr('Maçã'), 222, [Medida(tr('unidade média'), 130)]),
  _Rapido('laranja', tr('Laranja pera'), 214, [Medida(tr('unidade média'), 130)]),
  _Rapido('mamao', tr('Mamão papaia'), 226, [Medida(tr('meia unidade'), 150)]),
  _Rapido('manteiga', tr('Manteiga'), 261, [Medida(tr('ponta de faca'), 5)]),
  _Rapido('amendoim', tr('Amendoim torrado'), 558, [Medida(tr('colher de sopa'), 15), Medida('punhado', 30)]),
];

/// A TACO não traz valores do leite integral líquido. Valores da USDA
/// (FoodData Central, "Milk, whole, 3.25% milkfat"), por 100 ml.
Alimento get _leite => Alimento(
  id: 'leite',
  nome: tr('Leite integral'),
  fonte: 'USDA',
  base: 'Milk, whole, 3.25% milkfat (a TACO não traz leite líquido)',
  por100: Macros(61, 3.2, 4.8, 3.3),
  medidas: [Medida(tr('copo (200 ml)'), 200)],
);

/// Catálogo de alimentos: TACO completa (vem no app, funciona sem internet) + lista rápida.
class Alimentos {
  static List<Alimento> _taco = [];
  static List<Alimento> _rapidosCache = [];
  static Map<String, Alimento> _porId = {};

  /// Ids da lista rápida na ordem inicial (arroz, frango, ovo, banana, cenoura, aveia, leite, pão de queijo...).
  static List<String> get ordemInicial => [for (final r in _rapidos.take(6)) r.chave, 'leite', for (final r in _rapidos.skip(6)) r.chave];

  static bool get carregado => _taco.isNotEmpty;

  static Future<void> carregar() async {
    if (carregado) return;
    usar(jsonDecode(await rootBundle.loadString('assets/taco.json')) as List);
  }

  /// Monta o catálogo a partir das linhas de assets/taco.json (separado para os testes).
  static void usar(List linhas) {
    _linhas = linhas;
    _taco = [
      for (final l in linhas)
        Alimento(
          id: 'taco:${l[0]}',
          nome: '${l[1]}',
          fonte: 'TACO',
          por100: Macros((l[3] as num).toDouble(), (l[4] as num).toDouble(), (l[5] as num).toDouble(), (l[6] as num).toDouble()),
        ),
    ];
    final taco = {for (final a in _taco) a.id: a};
    _rapidosCache = [];
    for (final r in _rapidos) {
      final t = taco['taco:${r.taco}'];
      if (t == null) continue;
      _rapidosCache.add(Alimento(id: r.chave, nome: r.nome, fonte: 'TACO', base: t.nome, por100: t.por100, medidas: r.medidas));
    }
    _rapidosCache.insert(6.clamp(0, _rapidosCache.length), _leite);
    _porId = {...taco, for (final a in _rapidosCache) a.id: a};
  }

  static List? _linhas;

  /// Refaz os nomes da lista rápida no idioma ativo (chamado ao trocar o idioma).
  static void retraduzir() {
    if (_linhas != null) usar(_linhas!);
  }

  static Alimento? porId(String id) => _porId[id];

  /// Lista rápida ordenada: os mais usados primeiro, empate pela ordem inicial.
  static List<Alimento> rapidos(Map<String, int> usos) {
    final ordem = ordemInicial;
    final l = [..._rapidosCache];
    l.sort((a, b) {
      final d = (usos[b.id] ?? 0).compareTo(usos[a.id] ?? 0);
      return d != 0 ? d : ordem.indexOf(a.id).compareTo(ordem.indexOf(b.id));
    });
    return l;
  }

  /// Busca sem acento na lista rápida e na TACO inteira.
  static List<Alimento> buscar(String q, {int limite = 40}) {
    final termos = semAcento(q).split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (termos.isEmpty) return [];
    bool bate(Alimento a) {
      final alvo = semAcento('${a.nome} ${a.base ?? ''}');
      return termos.every(alvo.contains);
    }

    final vistos = <String>{};
    final out = <Alimento>[];
    for (final a in [..._rapidosCache, ..._taco]) {
      if (out.length >= limite) break;
      if (bate(a) && vistos.add(a.base ?? a.nome)) out.add(a);
    }
    return out;
  }

  /// A TACO inteira (591 alimentos com energia informada).
  static List<Alimento> get todosTaco => _taco;
}

String semAcento(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ', para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? para[i] : ch);
  }
  return b.toString();
}
