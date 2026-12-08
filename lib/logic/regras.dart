import '../data/plano.dart';
import '../models/dia.dart';
import '../models/perfil.dart';
import 'prescricao.dart';
import 'treinos.dart';
export 'treinos.dart';
import '../util/datas.dart';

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
  if (w <= 2) return 'pare com 3 repetições sobrando';
  if (w <= 4) return 'pare com 2 repetições sobrando';
  if (w <= 6) return 'pare com 1 a 2 repetições sobrando';
  if (w == 7) return 'mantenha as cargas da semana 6';
  if (w == 8) return 'semana de avaliação e alívio';
  return 'ciclo 1 terminou: combine o ciclo 2 com seu coach';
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
  'maquina' => 'Máquina',
  'leg' => 'Máquina',
  'polia' => 'Polia',
  'smith' => 'Smith',
  'barra' => 'Barra',
  'halter' => 'Halteres',
  'mochila' => 'Mochila',
  'garrafa' => 'Garrafas de água',
  _ => 'Peso do corpo',
};

String sugestao(Exercicio ex, Variante v, UltimaVez? uv, String k) {
  final r = faixa(ex, v);
  if (uv == null) {
    if (v.tempo) return '';
    if (v.inc == null) return 'Primeira vez: faça cada série com boa forma, pare quando sentir que faltam só 2 ou 3 repetições e anote quantas fez.';
    if (v.inc == 'mochila') {
      return 'Primeira vez: coloque alguns livros ou garrafas de água na mochila. Anotar o peso é opcional: suba na balança com e sem a mochila e veja a diferença.';
    }
    if (v.inc == 'garrafa') return 'Primeira vez: comece com garrafas de 1,5 litro cheias (cerca de 1,5 kg cada). Anotar o peso é opcional.';
    if (rx != null || v.ref == null) return 'Primeira vez neste exercício: faça o teste de carga abaixo e o app calcula o seu peso.';
    return (v.ref != null && v.ref! > 0) ? 'Carga de referência: ${v.refTxt}.' : 'Ponto de partida: ${v.refTxt}. Faça uma série de teste e ajuste.';
  }
  final sets = uv.sets.whereType<Serie>().where((s) => s.reps != null).toList();
  if (sets.isEmpty) {
    return soPesoDoCorpo(v)
        ? 'Repita e anote as repetições.'
        : 'Última carga: ${fmtKg(uv.sets.whereType<Serie>().firstOrNull?.kg)} kg. Repita e anote as repetições.';
  }
  final topo = sets.every((s) => s.reps! >= r[1]), abaixo = sets.any((s) => s.reps! < r[0]);
  if (v.tempo) return topo ? 'Segurou o tempo máximo em todas. Pode somar 5 a 10 s.' : 'Mantenha o tempo e capriche na forma.';
  if (topo && semanaCiclo(k) == 7) return 'Bateu ${r[1]} em todas, mas esta é a semana de manter as cargas da semana 6. Repita a carga.';
  if (topo && semanaCiclo(k) >= 8) return 'Bateu ${r[1]} em todas. Semana de avaliação: não suba a carga agora.';
  if (topo && v.inc != null) return 'Bateu ${r[1]} em todas da última vez. Pode subir: ${plano.incrementos[v.inc]}.';
  if (topo) {
    return 'Bateu ${r[1]} em todas da última vez. Deixe mais difícil: desça em 3 segundos ou passe para uma versão mais difícil em "Fazer de outro jeito".';
  }
  if (abaixo && soPesoDoCorpo(v)) {
    return 'Na última vez ficou abaixo de ${r[0]} em alguma série. Repita até completar a faixa (se não sair, use uma versão mais fácil).';
  }
  if (abaixo) return 'Na última vez ficou abaixo de ${r[0]} em alguma série. Mantenha a carga (ou desça um pouco) até completar a faixa.';
  return soPesoDoCorpo(v) ? 'Tente 1 repetição a mais por série.' : 'Mantenha a carga e tente 1 repetição a mais por série.';
}

/// Nome do exercício (variante) pelo id. Se não achar, devolve o próprio id.
String nomeVariante(String id) => acharVariante(id)?.$2.nome ?? id;

/// Séries em texto: "40 × 10" com carga, "10 rep" no peso do corpo, "30 s" nos de tempo.
String fmtSets(List<Serie?> sets, {bool tempo = false}) =>
    sets.whereType<Serie>().map((s) => tempo ? '${s.reps ?? '?'} s' : (s.kg == null ? '${s.reps ?? '?'} rep' : '${fmtKg(s.kg)} × ${s.reps ?? '?'}')).join(', ');

String resumoTreino(Map<String, Dia> dias, String k) {
  final d = dias[k] ?? Dia(k), tipo = tipoDo(dias, k), partes = <String>[];
  final tr = treinoDe(tipo);
  if (tr != null) {
    for (final ex in tr.ex) {
      final v = variante(dias, ex, k);
      final s = (d.ex[v.id] ?? []).where((x) => x != null && x.temDado).toList();
      if (s.isNotEmpty) partes.add('${v.nome}: ${fmtSets(s, tempo: v.tempo)}');
    }
  }
  if (tipo == 'cardio' && d.cardioMin != null) {
    partes.add('Cardio ${fmtKg(d.cardioMin)} min${d.cardioAp?.isNotEmpty == true ? ' (${d.cardioAp})' : ''}');
  }
  if (d.along) partes.add('alongamento feito');
  return '${nomeTipo(tipo)}${d.inicio != null ? ' · ${d.inicio}–${d.fim ?? '?'}' : ''}${partes.isNotEmpty ? ' · ${partes.join(' · ')}' : ' · sem séries anotadas'}';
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
    'Agora: $k ${agoraHM()} (semana ${semanaCiclo(k)} do ciclo; ${rirTexto(k)}).',
    'Hoje: ${nomeTipo(tipo)}; status ${d.status ?? 'pendente'}. ${resumoTreino(dias, k)}.',
    'Proteína hoje: ${d.proteina} g (${d.refeicoes.isEmpty ? 'nada registrado' : d.refeicoes.map((m) => '${m.hora} ${m.desc} ${m.prot}g').join('; ')}).',
  ];
  if (treinoDe(tipo) != null) {
    l.add(
      'Exercícios de hoje: ${treinoDe(tipo)!.ex.map((ex) {
        final v = variante(dias, ex, k), uv = ultimaVez(dias, v.id, k), r = faixa(ex, v);
        return '${v.nome}, ${nSeries(ex.s, k)}×${r[0]}–${r[1]}${uv != null ? ', última vez ${fmtData(uv.k)} ${fmtSets(uv.sets, tempo: v.tempo)}' : ', referência ${v.refTxt}'}';
      }).join(' | ')}',
    );
  }
  final ult = <String>[];
  for (var i = 1; i <= 7; i++) {
    final x = addDays(k, -i), dd = dias[x] ?? Dia(x);
    ult.add(
      '${fmtData(x)} ${nomeTipo(tipoDo(dias, x))} ${dd.status ?? 'sem registro'}, prot ${dd.proteina > 0 ? dd.proteina : '—'}g, sono ${fmtH(dd.sonoHoras)}${dd.pesoKg != null ? ', peso ${fmtKg(dd.pesoKg)}' : ''}',
    );
  }
  l.add('Últimos 7 dias: ${ult.join(' | ')}');
  l.add(
    'Como o app funciona: se não der para ir à academia, a pessoa troca o treino do dia por um treino em casa tocando em "Treinar em casa hoje" no cartão do treino '
    '(abas Hoje ou Treino), com vídeos, séries e descanso cronometrado. Treinos em casa: Casa A (superior), Casa B (pernas e core), Casa C (corpo inteiro), '
    'sem equipamento (peso do corpo, mochila com livros, garrafas de água). Puxadas em casa são só remada com mochila e superman: '
    'nunca sugira mesa, barra, porta ou apoio improvisado para puxar.',
  );
  return l.join('\n');
}

String perfilTexto(Perfil p) {
  final r = prescrever(p);
  return 'Perfil: ${p.sexo == 'f' ? 'mulher' : 'homem'}, ${p.idade} anos, ${fmtKg(p.pesoKg)} kg, ${p.alturaCm} cm; objetivo ${nomesObjetivo[p.objetivo]}; '
      'experiência ${p.experiencia}; ${p.dias} dias/semana; treina ${p.emCasa ? 'em casa, sem equipamento' : 'na academia'}. Plano: ${r.series} séries de ${r.repMin}–${r.repMax}, descanso ${r.descansoTxt}, '
      '~${r.kcal} kcal/dia, proteína ${r.protMin}–${r.protMax} g.${p.precisaLiberacao ? ' Respondeu SIM em perguntas de saúde: orientar liberação médica.' : ''}';
}
