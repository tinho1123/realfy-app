import '../models/dia.dart';
import '../util/datas.dart';
import 'agua.dart';
import 'recordes.dart';
import 'regras.dart';

/// Resumo completo de uma semana (segunda a domingo): treinos, proteína, sono,
/// água, peso e recordes. Base do check-in de domingo.
class ResumoSemanal {
  final String de, ate; // segunda e domingo (AAAA-MM-DD)
  final List<String> diasSemana;

  /// Treinos feitos e previstos pela semana do plano.
  final int musFeitos, musMeta, carFeitos, carMeta;

  /// Dias com treino marcado como feito: data → tipo (A, B, C, cardio…).
  final Map<String, String> treinosFeitos;

  /// Proteína: média dos dias registrados e quantos dias bateram o mínimo.
  final double? protMedia;
  final int protDias, protNaMeta, protMeta;

  /// Sono: média das noites registradas e quantas tiveram 7 h ou mais.
  final double? sonoMedia;
  final int sonoDias, sono7h;

  /// Água: média dos dias registrados (ml) e quantos bateram a meta do dia.
  final int? aguaMedia;
  final int aguaDias, aguaNaMeta;

  /// Último peso da semana e último peso antes dela (preferindo pesagens em jejum).
  final (String, double)? pesoAtual, pesoAnterior;

  /// Recordes batidos na semana (data, recorde).
  final List<(String, RecordeNovo)> recordes;

  const ResumoSemanal({
    required this.de,
    required this.ate,
    required this.diasSemana,
    required this.musFeitos,
    required this.musMeta,
    required this.carFeitos,
    required this.carMeta,
    required this.treinosFeitos,
    required this.protMedia,
    required this.protDias,
    required this.protNaMeta,
    required this.protMeta,
    required this.sonoMedia,
    required this.sonoDias,
    required this.sono7h,
    required this.aguaMedia,
    required this.aguaDias,
    required this.aguaNaMeta,
    required this.pesoAtual,
    required this.pesoAnterior,
    required this.recordes,
  });

  /// Diferença de peso para a pesagem anterior (kg). Nula sem as duas pesagens.
  double? get variacaoPeso => (pesoAtual != null && pesoAnterior != null) ? ((pesoAtual!.$2 - pesoAnterior!.$2) * 10).round() / 10 : null;

  bool get vazio => treinosFeitos.isEmpty && protDias == 0 && sonoDias == 0 && aguaDias == 0 && pesoAtual == null;
}

/// Domingo que fecha a semana do dia [k] (a semana vai de segunda a domingo).
String domingoDaSemana(String k) => diaSemana(k) == 0 ? k : addDays(lastSunday(k), 7);

/// Último peso registrado entre [de] e [ate] (inclusive). Prefere pesagem em jejum.
(String, double)? _pesoEntre(Map<String, Dia> dias, String? de, String ate) {
  final ks = dias.keys.where((x) => x.compareTo(ate) <= 0 && (de == null || x.compareTo(de) >= 0) && dias[x]!.pesoKg != null).toList()
    ..sort((a, b) => b.compareTo(a));
  if (ks.isEmpty) return null;
  final k = ks.firstWhere((x) => dias[x]!.pesoJejum, orElse: () => ks.first);
  return (k, dias[k]!.pesoKg!);
}

ResumoSemanal resumoSemanal(Map<String, Dia> dias, String domingo) {
  final ks = [for (var i = 6; i >= 0; i--) addDays(domingo, -i)];
  var musFeitos = 0, musMeta = 0, carFeitos = 0, carMeta = 0;
  final feitos = <String, String>{};
  final prots = <int>[], aguas = <int>[];
  final sonos = <double>[];
  var protNaMeta = 0, aguaNaMeta = 0;
  final recs = <(String, RecordeNovo)>[];
  for (final x in ks) {
    final previsto = semanaPadrao[diaSemana(x)] ?? 'descanso';
    if (isMusc(previsto)) musMeta++;
    if (previsto == 'cardio') carMeta++;
    final d = dias[x] ?? Dia(x), t = tipoDo(dias, x);
    if (d.status == 'feito') {
      feitos[x] = t;
      if (isMusc(t)) musFeitos++;
      if (t == 'cardio') carFeitos++;
    }
    if (d.proteina > 0) {
      prots.add(d.proteina);
      if (d.proteina >= protMin) protNaMeta++;
    }
    final h = d.sonoHoras;
    if (h != null) sonos.add(h);
    if (d.aguaMl > 0) {
      aguas.add(d.aguaMl);
      if (d.aguaMl >= metaAguaDia(dias, x)) aguaNaMeta++;
    }
    for (final r in recordesBatidos(dias, x)) {
      recs.add((x, r));
    }
  }
  double? media(List<num> l) => l.isEmpty ? null : l.fold<num>(0, (a, b) => a + b) / l.length;
  return ResumoSemanal(
    de: ks.first,
    ate: domingo,
    diasSemana: ks,
    musFeitos: musFeitos,
    musMeta: musMeta,
    carFeitos: carFeitos,
    carMeta: carMeta,
    treinosFeitos: feitos,
    protMedia: media(prots),
    protDias: prots.length,
    protNaMeta: protNaMeta,
    protMeta: protMin,
    sonoMedia: media(sonos),
    sonoDias: sonos.length,
    sono7h: sonos.where((h) => h >= 7).length,
    aguaMedia: media(aguas)?.round(),
    aguaDias: aguas.length,
    aguaNaMeta: aguaNaMeta,
    pesoAtual: _pesoEntre(dias, ks.first, domingo),
    pesoAnterior: _pesoEntre(dias, null, addDays(ks.first, -1)),
    recordes: recs,
  );
}

/// Variação de peso em texto: "+0,4 kg", "−0,3 kg", "mantido".
String fmtVariacao(double v) => v == 0 ? 'mantido' : '${v > 0 ? '+' : '−'}${fmtKg(v.abs())} kg';

/// Pontos de atenção e elogios da semana, só com base no que foi registrado.
/// [hojeK] separa a semana em andamento: treinos ainda por vir não contam como falta.
List<String> destaques(ResumoSemanal r, {String? hojeK}) {
  final out = <String>[], k = hojeK ?? hoje(), emAndamento = r.ate.compareTo(k) > 0;
  if (r.musMeta > 0) {
    if (r.musFeitos >= r.musMeta) {
      out.add('Fez todas as ${r.musMeta} sessões de musculação. Consistência é o que mais conta.');
    } else if (emAndamento) {
      out.add('Musculação: ${r.musFeitos} de ${r.musMeta} sessões até agora. Faltam ${r.musMeta - r.musFeitos} nesta semana.');
    } else {
      out.add('Musculação: ${r.musFeitos} de ${r.musMeta} sessões. Tente não deixar faltar na próxima semana.');
    }
  }
  if (r.protMedia != null && r.protMedia! < r.protMeta) {
    out.add('Proteína média abaixo de ${r.protMeta} g. Somar ovos ou frango numa refeição resolve.');
  }
  if (r.protDias > 0 && r.protDias < 5) out.add('Proteína registrada em só ${r.protDias} dias: anote todos para a média ficar real.');
  if (r.sonoMedia != null && r.sonoMedia! < 7) out.add('Sono médio abaixo de 7 h. Recuperação e ganho de músculo dependem dele.');
  if (r.aguaDias > 0 && r.aguaNaMeta < r.aguaDias) out.add('Água: meta batida em ${r.aguaNaMeta} de ${r.aguaDias} dias registrados.');
  if (r.recordes.isNotEmpty) {
    out.add('${r.recordes.length == 1 ? '1 recorde novo' : '${r.recordes.length} recordes novos'} na semana. Está ficando mais forte!');
  }
  if (r.pesoAtual == null) out.add('${emAndamento ? 'Ainda sem' : 'Sem'} pesagem nesta semana. Pese na segunda, em jejum.');
  return out;
}

/// Texto do resumo para copiar (mandar para o coach ou guardar).
String resumoSemanalTexto(ResumoSemanal r, String Function(String id) nomeExercicio) {
  final l = <String>[
    'Resumo da semana ${fmtData(r.de)} a ${fmtData(r.ate)}',
    'Musculação: ${r.musFeitos}/${r.musMeta} · Cardio: ${r.carFeitos}/${r.carMeta}',
    'Proteína média: ${r.protMedia != null ? '${r.protMedia!.round()} g (${r.protDias} dias, ${r.protNaMeta} na meta de ${r.protMeta} g)' : 'sem registro'}',
    'Sono médio: ${r.sonoMedia != null ? '${fmtH(r.sonoMedia)} (${r.sonoDias} noites, ${r.sono7h} com 7 h ou mais)' : 'sem registro'}',
    'Água média: ${r.aguaMedia != null ? '${fmtLitros(r.aguaMedia!)} (${r.aguaDias} dias, ${r.aguaNaMeta} na meta)' : 'sem registro'}',
    'Peso: ${r.pesoAtual != null ? '${fmtKg(r.pesoAtual!.$2)} kg em ${fmtData(r.pesoAtual!.$1)}${r.variacaoPeso != null ? ' (${fmtVariacao(r.variacaoPeso!)} desde ${fmtData(r.pesoAnterior!.$1)})' : ''}' : 'sem pesagem'}',
    if (r.recordes.isEmpty) 'Recordes: nenhum',
    if (r.recordes.isNotEmpty)
      'Recordes: ${r.recordes.map((x) => '${nomeExercicio(x.$2.id)} ${fmtKg(x.$2.hoje.maxKg)} kg × ${x.$2.hoje.repsNoMax} (${fmtData(x.$1)})').join('; ')}',
  ];
  return l.join('\n');
}
