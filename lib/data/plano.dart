import 'dart:convert';

import 'package:flutter/services.dart';

/// Plano de treino e alimentação (assets/plano.json). Para mudar a ficha, edite o JSON.
/// Músculos trabalhados: principais (p) e os que ajudam (s). Chaves em widgets/musculos.dart.
class Musculos {
  final List<String> p, s;
  const Musculos(this.p, this.s);
  static Musculos? de(dynamic j) => j is Map ? Musculos(((j['p'] as List?) ?? []).cast<String>(), ((j['s'] as List?) ?? []).cast<String>()) : null;
}

class Variante {
  final String id, nome, refTxt;
  final double? ref;
  final String? inc, tec;
  final List<int>? r;
  final List<String>? poses;
  final bool tempo;
  final Musculos? musculos;

  /// Vídeo padrão do YouTube ("id" ou "id|s" para Shorts). A pessoa pode trocar no app.
  final String? yt;
  Variante.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      yt = j['yt'],
      musculos = Musculos.de(j['m']),
      nome = j['nome'],
      refTxt = j['refTxt'],
      ref = (j['ref'] as num?)?.toDouble(),
      inc = j['inc'],
      tec = j['tec'],
      r = (j['r'] as List?)?.cast<int>(),
      poses = (j['poses'] as List?)?.cast<String>(),
      tempo = j['tempo'] == true;
}

class Exercicio {
  final String k, s, d, tec;
  final String? guia;
  final List<int> r;
  final List<String> poses;
  final List<Variante> v;
  final Musculos? musculos;

  /// Exercício de um treino montado pela pessoa: séries, repetições e descanso
  /// são os que ela escolheu (não mudam com a avaliação nem com a semana do ciclo).
  final bool fixo;

  /// Exercício de casa (sem equipamento): a faixa de repetições é a do exercício,
  /// não a da avaliação, porque peso do corpo não dá para ajustar como carga.
  final bool casa;

  Exercicio.personalizado({required this.k, required Exercicio base, required this.v, required int series, required this.r, required this.d})
    : s = 'x$series',
      tec = base.tec,
      guia = base.guia,
      poses = base.poses,
      musculos = base.musculos,
      casa = base.casa,
      fixo = true;

  Exercicio.fromJson(Map<String, dynamic> j)
    : k = j['k'],
      musculos = Musculos.de(j['m']),
      s = j['s'],
      d = j['d'],
      tec = j['tec'],
      guia = j['guia'],
      r = (j['r'] as List).cast<int>(),
      poses = (j['poses'] as List).cast<String>(),
      v = (j['v'] as List).map((x) => Variante.fromJson(x)).toList(),
      casa = j['casa'] == true,
      fixo = false;
}

class Treino {
  final String nome, sub;
  final List<Exercicio> ex;
  const Treino(this.nome, this.sub, this.ex);

  /// Um item `{"ref": "<k>"}` reaproveita um exercício de um treino anterior (mesmo histórico e vídeo).
  Treino.fromJson(Map<String, dynamic> j, [Map<String, Exercicio> ja = const {}])
    : nome = j['nome'],
      sub = j['sub'],
      ex = (j['ex'] as List).map((x) => x['ref'] != null ? ja[x['ref']]! : Exercicio.fromJson(x)).toList();
}

class Atalho {
  final String d;
  final int p;
  Atalho(this.d, this.p);
}

class Plano {
  final String cicloInicio, sonoDeitar, sonoAcordar, guia;
  final int protMin, protMax;
  final Map<String, String> incrementos, tipoNome;
  final Map<int, String> semanaPadrao;
  final Map<String, Treino> treinos;
  final List<Atalho> atalhos;
  final List<List<String>> cardapio;

  Plano._(Map<String, dynamic> j)
    : cicloInicio = j['ciclo_inicio'],
      sonoDeitar = j['sono_deitar'],
      sonoAcordar = j['sono_acordar'],
      guia = j['guia'],
      protMin = j['prot_min'],
      protMax = j['prot_max'],
      incrementos = Map<String, String>.from(j['incrementos']),
      tipoNome = Map<String, String>.from(j['tipo_nome']),
      semanaPadrao = (j['semana_padrao'] as Map).map((k, v) => MapEntry(int.parse('$k'), '$v')),
      treinos = _treinos(j['treinos'] as Map),
      atalhos = (j['atalhos'] as List).map((a) => Atalho(a['d'], a['p'])).toList(),
      cardapio = (j['cardapio'] as List).map((c) => (c as List).cast<String>()).toList();

  static Map<String, Treino> _treinos(Map j) {
    final porChave = <String, Exercicio>{}, out = <String, Treino>{};
    j.forEach((k, v) {
      final t = Treino.fromJson(v, porChave);
      for (final e in t.ex) {
        porChave.putIfAbsent(e.k, () => e);
      }
      out['$k'] = t;
    });
    return out;
  }

  static late Plano atual;
  static Future<void> carregar() async {
    atual = Plano._(jsonDecode(await rootBundle.loadString('assets/plano.json')));
  }

  /// Todas as variações com carga (para o gráfico de evolução).
  List<(String, Variante)> get variantesComCarga => [
    for (final t in ['A', 'B', 'C'])
      for (final e in treinos[t]!.ex)
        for (final v in e.v)
          if (!v.tempo) (t, v),
  ];
}
