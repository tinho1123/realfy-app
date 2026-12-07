import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../logic/nutricao.dart';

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
const _rapidos = <_Rapido>[
  _Rapido('arroz', 'Arroz branco cozido', 3, [Medida('colher de sopa cheia', 25), Medida('colher de servir', 45)]),
  _Rapido('frango-passarinho', 'Frango a passarinho (airfryer)', 396, [Medida('pedaço (só a carne)', 25)]),
  _Rapido('ovo-cozido', 'Ovo cozido', 488, [Medida('unidade', 50)]),
  _Rapido('banana-prata', 'Banana prata', 182, [Medida('unidade média', 60)]),
  _Rapido('cenoura', 'Cenoura crua', 110, [Medida('colher de sopa ralada', 12), Medida('unidade média', 80)]),
  _Rapido('aveia', 'Aveia em flocos', 7, [Medida('colher de sopa', 15)]),
  // Leite: posição 7, mas os dados vêm da USDA (ver _leite).
  _Rapido('pao-de-queijo', 'Pão de queijo', 140, [Medida('unidade média', 40), Medida('unidade pequena', 15)]),
  _Rapido('ovo-frito', 'Ovo frito', 490, [Medida('unidade', 50)]),
  _Rapido('peito-frango', 'Peito de frango grelhado', 410, [Medida('filé médio', 100)]),
  _Rapido('feijao-carioca', 'Feijão carioca cozido', 561, [Medida('concha média', 80)]),
  _Rapido('feijao-preto', 'Feijão preto cozido', 567, [Medida('concha média', 80)]),
  _Rapido('cenoura-cozida', 'Cenoura cozida', 109, [Medida('colher de sopa', 25)]),
  _Rapido('banana-nanica', 'Banana nanica', 179, [Medida('unidade média', 90)]),
  _Rapido('pao-frances', 'Pão francês', 53, [Medida('unidade', 50)]),
  _Rapido('cafe', 'Café sem açúcar', 471, [Medida('xícara (50 ml)', 50), Medida('copo (200 ml)', 200)]),
  _Rapido('acucar', 'Açúcar', 494, [Medida('colher de chá', 5)]),
  _Rapido('azeite', 'Azeite de oliva', 260, [Medida('colher de chá', 4), Medida('colher de sopa', 13)]),
  _Rapido('batata-doce', 'Batata-doce cozida', 88, [Medida('pedaço médio', 100)]),
  _Rapido('batata', 'Batata inglesa cozida', 91, [Medida('unidade média', 130)]),
  _Rapido('mandioca', 'Mandioca (aipim) cozida', 129, [Medida('pedaço médio', 100)]),
  _Rapido('cuscuz', 'Cuscuz de milho', 533, [Medida('pedaço médio', 100)]),
  _Rapido('patinho', 'Bife de patinho grelhado', 377, [Medida('bife médio', 100)]),
  _Rapido('carne-moida', 'Carne moída (acém) cozida', 326, [Medida('colher de sopa cheia', 25)]),
  _Rapido('atum', 'Atum em lata (óleo)', 277, [Medida('lata drenada', 120), Medida('colher de sopa', 20)]),
  _Rapido('iogurte', 'Iogurte natural', 448, [Medida('pote', 170)]),
  _Rapido('queijo-minas', 'Queijo minas frescal', 461, [Medida('fatia média', 30)]),
  _Rapido('tomate', 'Tomate', 157, [Medida('rodela', 15), Medida('unidade média', 100)]),
  _Rapido('alface', 'Alface crespa', 78, [Medida('folha', 10)]),
  _Rapido('brocolis', 'Brócolis cozido', 100, [Medida('ramo', 20)]),
  _Rapido('maca', 'Maçã', 222, [Medida('unidade média', 130)]),
  _Rapido('laranja', 'Laranja pera', 214, [Medida('unidade média', 130)]),
  _Rapido('mamao', 'Mamão papaia', 226, [Medida('meia unidade', 150)]),
  _Rapido('manteiga', 'Manteiga', 261, [Medida('ponta de faca', 5)]),
  _Rapido('amendoim', 'Amendoim torrado', 558, [Medida('colher de sopa', 15), Medida('punhado', 30)]),
];

/// A TACO não traz valores do leite integral líquido. Valores da USDA
/// (FoodData Central, "Milk, whole, 3.25% milkfat"), por 100 ml.
const _leite = Alimento(
  id: 'leite',
  nome: 'Leite integral',
  fonte: 'USDA',
  base: 'Milk, whole, 3.25% milkfat (a TACO não traz leite líquido)',
  por100: Macros(61, 3.2, 4.8, 3.3),
  medidas: [Medida('copo (200 ml)', 200)],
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
