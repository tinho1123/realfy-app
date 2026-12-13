import '../models/dia.dart';
import '../util/datas.dart';
import 'agua.dart';
import 'recordes.dart';
import 'regras.dart';
import '../l10n/tr.dart';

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
      out.add(tr('Fez todas as {0} sessões de musculação. Consistência é o que mais conta.', [r.musMeta]));
    } else if (emAndamento) {
      out.add(tr('Musculação: {0} de {1} sessões até agora. Faltam {2} nesta semana.', [r.musFeitos, r.musMeta, r.musMeta - r.musFeitos]));
    } else {
      out.add(tr('Musculação: {0} de {1} sessões. Tente não deixar faltar na próxima semana.', [r.musFeitos, r.musMeta]));
    }
  }
  if (r.protMedia != null && r.protMedia! < r.protMeta) {
    out.add(tr('Proteína média abaixo de {0} g. Somar ovos ou frango numa refeição resolve.', [r.protMeta]));
  }
  if (r.protDias > 0 && r.protDias < 5) out.add(tr('Proteína registrada em só {0} dias: anote todos para a média ficar real.', [r.protDias]));
  if (r.sonoMedia != null && r.sonoMedia! < 7) out.add(tr('Sono médio abaixo de 7 h. Recuperação e ganho de músculo dependem dele.'));
  if (r.aguaDias > 0 && r.aguaNaMeta < r.aguaDias) out.add(tr('Água: meta batida em {0} de {1} dias registrados.', [r.aguaNaMeta, r.aguaDias]));
  if (r.recordes.isNotEmpty) {
    out.add(
      tr('{0} na semana. Está ficando mais forte!', [
        r.recordes.length == 1 ? tr('1 recorde novo') : tr('{0} recordes novos', [r.recordes.length]),
      ]),
    );
  }
  if (r.pesoAtual == null) out.add(tr('{0} pesagem nesta semana. Pese na segunda, em jejum.', [emAndamento ? tr('Ainda sem') : tr('Sem')]));
  return out;
}

/// Texto do resumo para copiar (mandar para o coach ou guardar).
String resumoSemanalTexto(ResumoSemanal r, String Function(String id) nomeExercicio) {
  final l = <String>[
    tr('Resumo da semana {0} a {1}', [fmtData(r.de), fmtData(r.ate)]),
    tr('Musculação: {0}/{1} · Cardio: {2}/{3}', [r.musFeitos, r.musMeta, r.carFeitos, r.carMeta]),
    tr('Proteína média: {0}', [
      r.protMedia != null ? tr('{0} g ({1} dias, {2} na meta de {3} g)', [r.protMedia!.round(), r.protDias, r.protNaMeta, r.protMeta]) : tr('sem registro'),
    ]),
    tr('Sono médio: {0}', [
      r.sonoMedia != null ? tr('{0} ({1} noites, {2} com 7 h ou mais)', [fmtH(r.sonoMedia), r.sonoDias, r.sono7h]) : tr('sem registro'),
    ]),
    tr('Água média: {0}', [
      r.aguaMedia != null ? tr('{0} ({1} dias, {2} na meta)', [fmtLitros(r.aguaMedia!), r.aguaDias, r.aguaNaMeta]) : tr('sem registro'),
    ]),
    tr('Peso: {0}', [
      r.pesoAtual != null
          ? tr('{0} kg em {1}{2}', [
              fmtKg(r.pesoAtual!.$2),
              fmtData(r.pesoAtual!.$1),
              r.variacaoPeso != null ? tr(' ({0} desde {1})', [fmtVariacao(r.variacaoPeso!), fmtData(r.pesoAnterior!.$1)]) : '',
            ])
          : tr('sem pesagem'),
    ]),
    if (r.recordes.isEmpty) tr('Recordes: nenhum'),
    if (r.recordes.isNotEmpty)
      tr('Recordes: {0}', [
        r.recordes.map((x) => tr('{0} {1} kg × {2} ({3})', [nomeExercicio(x.$2.id), fmtKg(x.$2.hoje.maxKg), x.$2.hoje.repsNoMax, fmtData(x.$1)])).join('; '),
      ]),
  ];
  return l.join('\n');
}
