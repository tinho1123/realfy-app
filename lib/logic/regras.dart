import '../data/plano.dart';
import '../models/dia.dart';
import '../models/perfil.dart';
import 'prescricao.dart';
import '../util/datas.dart';

/// Regras do plano (progressão, séries por semana, resumos). Mesma lógica do protótipo.
Plano get plano => Plano.atual;

String get cicloInicio => perfilAtual?.inicio ?? plano.cicloInicio;
int semanaCiclo(String k) => (diffDays(cicloInicio, k) / 7).floor() + 1;

/// Séries do exercício. Com avaliação feita, vem do objetivo/experiência
/// (iniciante faz uma série a menos nas 2 primeiras semanas).
int nSeries(String s, String k) {
  final p = rx;
  if (p != null) return p.iniciante && semanaCiclo(k) <= 2 ? (p.series - 1).clamp(2, 9) : p.series;
  return s == '2-3' ? (semanaCiclo(k) <= 2 ? 2 : 3) : int.parse(s);
}

/// Faixa de repetições (ou segundos, nos exercícios de tempo).
List<int> faixa(Exercicio ex, Variante v) {
  final p = rx;
  if (v.tempo || p == null) return v.r ?? ex.r;
  return [p.repMin, p.repMax];
}

/// Descanso entre séries.
String descansoDe(Exercicio ex) {
  final p = rx;
  return p != null && p.objetivo != 'massa' ? p.descansoTxt : ex.d;
}

Map<int, String> get semanaPadrao => rx?.semana ?? plano.semanaPadrao;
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

String tipoDo(Map<String, Dia> dias, String k) => dias[k]?.tipo ?? semanaPadrao[diaSemana(k)]!;
bool isMusc(String t) => t == 'A' || t == 'B' || t == 'C';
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
  _ => 'Peso do corpo',
};

String sugestao(Exercicio ex, Variante v, UltimaVez? uv, String k) {
  final r = faixa(ex, v);
  if (uv == null) {
    if (v.tempo) return '';
    if (rx != null || v.ref == null) return 'Primeira vez neste exercício: faça o teste de carga abaixo e o app calcula o seu peso.';
    return (v.ref != null && v.ref! > 0) ? 'Carga de referência: ${v.refTxt}.' : 'Ponto de partida: ${v.refTxt}. Faça uma série de teste e ajuste.';
  }
  final sets = uv.sets.whereType<Serie>().where((s) => s.reps != null).toList();
  if (sets.isEmpty) return 'Última carga: ${fmtKg(uv.sets.whereType<Serie>().firstOrNull?.kg)} kg. Repita e anote as repetições.';
  final topo = sets.every((s) => s.reps! >= r[1]), abaixo = sets.any((s) => s.reps! < r[0]);
  if (v.tempo) return topo ? 'Segurou o tempo máximo em todas. Pode somar 5 a 10 s.' : 'Mantenha o tempo e capriche na forma.';
  if (topo && semanaCiclo(k) == 7) return 'Bateu ${r[1]} em todas, mas esta é a semana de manter as cargas da semana 6. Repita a carga.';
  if (topo && semanaCiclo(k) >= 8) return 'Bateu ${r[1]} em todas. Semana de avaliação: não suba a carga agora.';
  if (topo && v.inc != null) return 'Bateu ${r[1]} em todas da última vez. Pode subir: ${plano.incrementos[v.inc]}.';
  if (abaixo) return 'Na última vez ficou abaixo de ${r[0]} em alguma série. Mantenha a carga (ou desça um pouco) até completar a faixa.';
  return 'Mantenha a carga e tente 1 repetição a mais por série.';
}

String fmtSets(List<Serie?> sets, {bool tempo = false}) =>
    sets.whereType<Serie>().map((s) => tempo ? '${s.reps ?? '?'} s' : '${fmtKg(s.kg)} × ${s.reps ?? '?'}').join(', ');

String resumoTreino(Map<String, Dia> dias, String k) {
  final d = dias[k] ?? Dia(k), tipo = tipoDo(dias, k), partes = <String>[];
  if (isMusc(tipo)) {
    for (final ex in plano.treinos[tipo]!.ex) {
      final v = variante(dias, ex, k);
      final s = (d.ex[v.id] ?? []).where((x) => x != null && x.temDado).toList();
      if (s.isNotEmpty) partes.add('${v.nome}: ${fmtSets(s, tempo: v.tempo)}');
    }
  }
  if (tipo == 'cardio' && d.cardioMin != null) {
    partes.add('Cardio ${fmtKg(d.cardioMin)} min${d.cardioAp?.isNotEmpty == true ? ' (${d.cardioAp})' : ''}');
  }
  if (d.along) partes.add('alongamento feito');
  return '${plano.tipoNome[tipo]}${d.inicio != null ? ' · ${d.inicio}–${d.fim ?? '?'}' : ''}${partes.isNotEmpty ? ' · ${partes.join(' · ')}' : ' · sem séries anotadas'}';
}

(String, double)? ultimoPeso(Map<String, Dia> dias) {
  final ks = dias.keys.toList()..sort((a, b) => b.compareTo(a));
  for (final k in ks) {
    if (dias[k]!.pesoKg != null) return (k, dias[k]!.pesoKg!);
  }
  return null;
}

String lastSunday(String k) => addDays(k, -diaSemana(k));

class ResumoSemana {
  int mus = 0, car = 0, protDias = 0, sonoDias = 0;
  double? prot, sono;
  List<String> pesos = [];
  late String de, ate;
}

ResumoSemana semanaResumo(Map<String, Dia> dias, String domingo) {
  final r = ResumoSemana()..ate = domingo;
  final ks = [for (var i = 6; i >= 0; i--) addDays(domingo, -i)];
  r.de = ks.first;
  final prots = <int>[], sonos = <double>[];
  for (final x in ks) {
    final t = tipoDo(dias, x), d = dias[x] ?? Dia(x);
    if (d.status == 'feito') {
      if (isMusc(t)) {
        r.mus++;
      } else if (t == 'cardio') {
        r.car++;
      }
    }
    if (d.proteina > 0) prots.add(d.proteina);
    final h = d.sonoHoras;
    if (h != null) sonos.add(h);
    if (d.pesoKg != null) r.pesos.add('${fmtKg(d.pesoKg)} kg (${fmtData(x)}${d.pesoJejum ? '' : ', sem jejum'})');
  }
  r.protDias = prots.length;
  r.sonoDias = sonos.length;
  if (prots.isNotEmpty) r.prot = prots.reduce((a, b) => a + b) / prots.length;
  if (sonos.isNotEmpty) r.sono = sonos.reduce((a, b) => a + b) / sonos.length;
  return r;
}

/// Texto com os dados reais registrados, enviado ao coach de IA.
String contexto(Map<String, Dia> dias, String k) {
  final d = dias[k] ?? Dia(k), tipo = tipoDo(dias, k);
  final l = <String>[
    if (perfilAtual != null) perfilTexto(perfilAtual!),
    'Agora: $k ${agoraHM()} (semana ${semanaCiclo(k)} do ciclo; ${rirTexto(k)}).',
    'Hoje: ${plano.tipoNome[tipo]}; status ${d.status ?? 'pendente'}. ${resumoTreino(dias, k)}.',
    'Proteína hoje: ${d.proteina} g (${d.refeicoes.isEmpty ? 'nada registrado' : d.refeicoes.map((m) => '${m.hora} ${m.desc} ${m.prot}g').join('; ')}).',
  ];
  if (isMusc(tipo)) {
    l.add(
      'Exercícios de hoje: ${plano.treinos[tipo]!.ex.map((ex) {
        final v = variante(dias, ex, k), uv = ultimaVez(dias, v.id, k), r = faixa(ex, v);
        return '${v.nome}, ${nSeries(ex.s, k)}×${r[0]}–${r[1]}${uv != null ? ', última vez ${fmtData(uv.k)} ${fmtSets(uv.sets, tempo: v.tempo)}' : ', referência ${v.refTxt}'}';
      }).join(' | ')}',
    );
  }
  final ult = <String>[];
  for (var i = 1; i <= 7; i++) {
    final x = addDays(k, -i), dd = dias[x] ?? Dia(x);
    ult.add(
      '${fmtData(x)} ${plano.tipoNome[tipoDo(dias, x)]} ${dd.status ?? 'sem registro'}, prot ${dd.proteina > 0 ? dd.proteina : '—'}g, sono ${fmtH(dd.sonoHoras)}${dd.pesoKg != null ? ', peso ${fmtKg(dd.pesoKg)}' : ''}',
    );
  }
  l.add('Últimos 7 dias: ${ult.join(' | ')}');
  return l.join('\n');
}

String perfilTexto(Perfil p) {
  final r = prescrever(p);
  return 'Perfil: ${p.sexo == 'f' ? 'mulher' : 'homem'}, ${p.idade} anos, ${fmtKg(p.pesoKg)} kg, ${p.alturaCm} cm; objetivo ${nomesObjetivo[p.objetivo]}; '
      'experiência ${p.experiencia}; ${p.dias} dias/semana. Plano: ${r.series} séries de ${r.repMin}–${r.repMax}, descanso ${r.descansoTxt}, '
      '~${r.kcal} kcal/dia, proteína ${r.protMin}–${r.protMax} g.${p.precisaLiberacao ? ' Respondeu SIM em perguntas de saúde: orientar liberação médica.' : ''}';
}
