import '../data/plano.dart';
import '../models/dia.dart';
import '../models/perfil.dart';
import 'prescricao.dart';
import 'treinos.dart';
export 'treinos.dart';
import '../util/datas.dart';
import '../l10n/tr.dart';

/// Regras do plano (progressão, séries por semana, resumos). Mesma lógica do protótipo.
Plano get plano => Plano.atual;

String get cicloInicio => perfilAtual?.inicio ?? plano.cicloInicio;
int semanaCiclo(String k) => (diffDays(cicloInicio, k) / 7).floor() + 1;

/// Séries do exercício. Com avaliação feita, vem do objetivo/experiência
/// (iniciante faz uma série a menos nas 2 primeiras semanas).
int nSeries(String s, String k) {
  if (s.startsWith('x')) return int.parse(s.substring(1)); // treino montado pela pessoa
  final p = rx;
  if (p != null) return p.iniciante && semanaCiclo(k) <= 2 ? (p.series - 1).clamp(2, 9) : p.series;
  return s == '2-3' ? (semanaCiclo(k) <= 2 ? 2 : 3) : int.parse(s);
}

/// Faixa de repetições (ou segundos, nos exercícios de tempo).
List<int> faixa(Exercicio ex, Variante v) {
  final p = rx;
  if (ex.fixo) return ex.r;
  if (v.tempo || ex.casa || p == null) return v.r ?? ex.r;
  return [p.repMin, p.repMax];
}

/// Exercício com carga de academia (halter, máquina, barra...): tem teste de carga e campo de kg.
bool temCargaAcademia(Variante v) => !v.tempo && v.inc != null && v.inc != 'mochila' && v.inc != 'garrafa';

/// Exercício só com o peso do corpo (sem campo de kg).
bool soPesoDoCorpo(Variante v) => v.tempo || v.inc == null;

/// Descanso entre séries.
String descansoDe(Exercicio ex) {
  final p = rx;
  if (ex.fixo) return ex.d;
  return p != null && p.objetivo != 'massa' ? p.descansoTxt : ex.d;
}

/// Semana em uso: a que a pessoa configurou, senão a da avaliação, senão a do plano.
Map<int, String> get semanaPadrao => semanaPersonalizada ?? rx?.semana ?? plano.semanaPadrao;
int get protMin => rx?.protMin ?? plano.protMin;
int get protMax => rx?.protMax ?? plano.protMax;

/// Repetições que devem sobrar na série (reserva), pela semana do ciclo.
int sobraReps(String k) {
  final w = semanaCiclo(k);
  return w <= 2 ? 3 : (w <= 4 ? 2 : 1);
}

String rirTexto(String k) {
  final w = semanaCiclo(k);
  if (w <= 2) return tr('pare com 3 repetições sobrando');
  if (w <= 4) return tr('pare com 2 repetições sobrando');
  if (w <= 6) return tr('pare com 1 a 2 repetições sobrando');
  if (w == 7) return tr('mantenha as cargas da semana 6');
  if (w == 8) return tr('semana de avaliação e alívio');
  return tr('ciclo 1 terminou: combine o ciclo 2 com seu coach');
}

/// Datas das fotos: 13/12, 10/01 e depois a cada 4 semanas, sempre cobrindo pelo menos até `ate`.
List<String> fotoDatas([String? ate]) {
  final limite = addDays(ate ?? hoje(), 28);
  final out = ['2026-12-13', '2027-01-10'];
  while (out.last.compareTo(limite) < 0) {
    out.add(addDays(out.last, 28));
  }
  return out;
}

String tipoDo(Map<String, Dia> dias, String k) => dias[k]?.tipo ?? semanaPadrao[diaSemana(k)] ?? 'descanso';
int protDia(Map<String, Dia> dias, String k) => dias[k]?.proteina ?? 0;

class UltimaVez {
  final String k;
  final List<Serie?> sets;
  UltimaVez(this.k, this.sets);
}

UltimaVez? ultimaVez(Map<String, Dia> dias, String vid, String antesDe) {
  final ks = dias.keys.where((k) => k.compareTo(antesDe) < 0).toList()..sort((a, b) => b.compareTo(a));
  for (final k in ks) {
    final s = dias[k]!.ex[vid];
    if (s != null && s.any((x) => x != null && x.temDado)) return UltimaVez(k, s);
  }
  return null;
}

/// Variante do exercício no dia [k]: a escolhida no dia ou, se não houver, a última
/// escolhida antes (quem não tem a máquina na academia não precisa trocar toda vez).
Variante variante(Map<String, Dia> dias, Exercicio ex, String k) {
  var sel = dias[k]?.variante[ex.k];
  if (sel == null) {
    String? quando;
    dias.forEach((x, d) {
      final v = d.variante[ex.k];
      if (v != null && x.compareTo(k) < 0 && (quando == null || x.compareTo(quando!) > 0)) {
        quando = x;
        sel = v;
      }
    });
  }
  return ex.v.firstWhere((x) => x.id == sel, orElse: () => ex.v.first);
}

/// Nome do equipamento de uma variante, pelo tipo de incremento de carga.
String equipamento(Variante v) => switch (v.inc) {
  'maquina' => tr('Máquina'),
  'leg' => tr('Máquina'),
  'polia' => tr('Polia'),
  'smith' => tr('Smith'),
  'barra' => tr('Barra'),
  'halter' => tr('Halteres'),
  'mochila' => tr('Mochila'),
  'garrafa' => tr('Garrafas de água'),
  _ => tr('Peso do corpo'),
};

String sugestao(Exercicio ex, Variante v, UltimaVez? uv, String k) {
  final r = faixa(ex, v);
  if (uv == null) {
    if (v.tempo) return '';
    if (v.inc == null) return tr('Primeira vez: faça cada série com boa forma, pare quando sentir que faltam só 2 ou 3 repetições e anote quantas fez.');
    if (v.inc == 'mochila') {
      return tr(
        'Primeira vez: coloque alguns livros ou garrafas de água na mochila. Anotar o peso é opcional: suba na balança com e sem a mochila e veja a diferença.',
      );
    }
    if (v.inc == 'garrafa') return tr('Primeira vez: comece com garrafas de 1,5 litro cheias (cerca de 1,5 kg cada). Anotar o peso é opcional.');
    if (rx != null || v.ref == null) return tr('Primeira vez neste exercício: faça o teste de carga abaixo e o app calcula o seu peso.');
    return (v.ref != null && v.ref! > 0)
        ? tr('Carga de referência: {0}.', [v.refTxt])
        : tr('Ponto de partida: {0}. Faça uma série de teste e ajuste.', [v.refTxt]);
  }
  final sets = uv.sets.whereType<Serie>().where((s) => s.reps != null).toList();
  if (sets.isEmpty) {
    return soPesoDoCorpo(v)
        ? tr('Repita e anote as repetições.')
        : tr('Última carga: {0} kg. Repita e anote as repetições.', [fmtKg(uv.sets.whereType<Serie>().firstOrNull?.kg)]);
  }
  final topo = sets.every((s) => s.reps! >= r[1]), abaixo = sets.any((s) => s.reps! < r[0]);
  if (v.tempo) return topo ? tr('Segurou o tempo máximo em todas. Pode somar 5 a 10 s.') : tr('Mantenha o tempo e capriche na forma.');
  if (topo && semanaCiclo(k) == 7) return tr('Bateu {0} em todas, mas esta é a semana de manter as cargas da semana 6. Repita a carga.', [r[1]]);
  if (topo && semanaCiclo(k) >= 8) return tr('Bateu {0} em todas. Semana de avaliação: não suba a carga agora.', [r[1]]);
  if (topo && v.inc != null) return tr('Bateu {0} em todas da última vez. Pode subir: {1}.', [r[1], plano.incrementos[v.inc]]);
  if (topo) {
    return tr('Bateu {0} em todas da última vez. Deixe mais difícil: desça em 3 segundos ou passe para uma versão mais difícil em "Fazer de outro jeito".', [
      r[1],
    ]);
  }
  if (abaixo && soPesoDoCorpo(v)) {
    return tr('Na última vez ficou abaixo de {0} em alguma série. Repita até completar a faixa (se não sair, use uma versão mais fácil).', [r[0]]);
  }
  if (abaixo) return tr('Na última vez ficou abaixo de {0} em alguma série. Mantenha a carga (ou desça um pouco) até completar a faixa.', [r[0]]);
  return soPesoDoCorpo(v) ? tr('Tente 1 repetição a mais por série.') : tr('Mantenha a carga e tente 1 repetição a mais por série.');
}

/// Nome do exercício (variante) pelo id. Se não achar, devolve o próprio id.
String nomeVariante(String id) => acharVariante(id)?.$2.nome ?? id;

/// Séries em texto: "40 × 10" com carga, "10 rep" no peso do corpo, "30 s" nos de tempo.
String fmtSets(List<Serie?> sets, {bool tempo = false}) =>
    sets.whereType<Serie>().map((s) => tempo ? '${s.reps ?? '?'} s' : (s.kg == null ? '${s.reps ?? '?'} rep' : '${fmtKg(s.kg)} × ${s.reps ?? '?'}')).join(', ');

String resumoTreino(Map<String, Dia> dias, String k) {
  final d = dias[k] ?? Dia(k), tipo = tipoDo(dias, k), partes = <String>[];
  final trn = treinoDe(tipo);
  if (trn != null) {
    for (final ex in trn.ex) {
      final v = variante(dias, ex, k);
      final s = (d.ex[v.id] ?? []).where((x) => x != null && x.temDado).toList();
      if (s.isNotEmpty) partes.add('${v.nome}: ${fmtSets(s, tempo: v.tempo)}');
    }
  }
  if (tipo == 'cardio' && d.cardioMin != null) {
    partes.add(tr('Cardio {0} min{1}', [fmtKg(d.cardioMin), d.cardioAp?.isNotEmpty == true ? ' (${d.cardioAp})' : '']));
  }
  if (d.along) partes.add(tr('alongamento feito'));
  return '${nomeTipo(tipo)}${d.inicio != null ? ' · ${d.inicio}–${d.fim ?? '?'}' : ''}${partes.isNotEmpty ? ' · ${partes.join(' · ')}' : tr(' · sem séries anotadas')}';
}

/// Último peso registrado (até o dia [ate], se informado).
(String, double)? ultimoPeso(Map<String, Dia> dias, {String? ate}) {
  final ks = dias.keys.where((k) => ate == null || k.compareTo(ate) <= 0).toList()..sort((a, b) => b.compareTo(a));
  for (final k in ks) {
    if (dias[k]!.pesoKg != null) return (k, dias[k]!.pesoKg!);
  }
  return null;
}

String lastSunday(String k) => addDays(k, -diaSemana(k));

/// Texto com os dados reais registrados, enviado ao coach de IA.
String contexto(Map<String, Dia> dias, String k) {
  final d = dias[k] ?? Dia(k), tipo = tipoDo(dias, k);
  final l = <String>[
    if (perfilAtual != null) perfilTexto(perfilAtual!),
    tr('Agora: {0} {1} (semana {2} do ciclo; {3}).', [k, agoraHM(), semanaCiclo(k), rirTexto(k)]),
    tr('Hoje: {0}; status {1}. {2}.', [nomeTipo(tipo), d.status ?? 'pendente', resumoTreino(dias, k)]),
    tr('Proteína hoje: {0} g ({1}).', [
      d.proteina,
      d.refeicoes.isEmpty ? tr('nada registrado') : d.refeicoes.map((m) => '${m.hora} ${m.desc} ${m.prot}g').join('; '),
    ]),
  ];
  if (treinoDe(tipo) != null) {
    l.add(
      tr('Exercícios de hoje: {0}', [
        treinoDe(tipo)!.ex
            .map((ex) {
              final v = variante(dias, ex, k), uv = ultimaVez(dias, v.id, k), r = faixa(ex, v);
              return '${v.nome}, ${nSeries(ex.s, k)}×${r[0]}–${r[1]}${uv != null ? tr(', última vez {0} {1}', [fmtData(uv.k), fmtSets(uv.sets, tempo: v.tempo)]) : tr(', referência {0}', [v.refTxt])}';
            })
            .join(' | '),
      ]),
    );
  }
  final ult = <String>[];
  for (var i = 1; i <= 7; i++) {
    final x = addDays(k, -i), dd = dias[x] ?? Dia(x);
    ult.add(
      tr('{0} {1} {2}, prot {3}g, sono {4}{5}', [
        fmtData(x),
        nomeTipo(tipoDo(dias, x)),
        dd.status ?? tr('sem registro'),
        dd.proteina > 0 ? dd.proteina : '—',
        fmtH(dd.sonoHoras),
        dd.pesoKg != null ? tr(', peso {0}', [fmtKg(dd.pesoKg)]) : '',
      ]),
    );
  }
  l.add(tr('Últimos 7 dias: {0}', [ult.join(' | ')]));
  l.add(
    tr(
      'Como o app funciona: se não der para ir à academia, a pessoa troca o treino do dia por um treino em casa tocando em "Treinar em casa hoje" no cartão do treino (abas Hoje ou Treino), com vídeos, séries e descanso cronometrado. Treinos em casa: Casa A (superior), Casa B (pernas e core), Casa C (corpo inteiro), sem equipamento (peso do corpo, mochila com livros, garrafas de água). Puxadas em casa são só remada com mochila e superman: nunca sugira mesa, barra, porta ou apoio improvisado para puxar.',
    ),
  );
  return l.join('\n');
}

String perfilTexto(Perfil p) {
  final r = prescrever(p);
  return tr(
    'Perfil: {0}, {1} anos, {2} kg, {3} cm; objetivo {4}; experiência {5}; {6} dias/semana; treina {7}. Plano: {8} séries de {9}–{10}, descanso {11}, ~{12} kcal/dia, proteína {13}–{14} g.{15}',
    [
      p.sexo == 'f' ? 'mulher' : 'homem',
      p.idade,
      fmtKg(p.pesoKg),
      p.alturaCm,
      nomesObjetivo[p.objetivo],
      p.experiencia,
      p.dias,
      p.emCasa ? tr('em casa, sem equipamento') : tr('na academia'),
      r.series,
      r.repMin,
      r.repMax,
      r.descansoTxt,
      r.kcal,
      r.protMin,
      r.protMax,
      p.precisaLiberacao ? tr(' Respondeu SIM em perguntas de saúde: orientar liberação médica.') : '',
    ],
  );
}
