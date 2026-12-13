import 'dart:math' as math;

import '../models/perfil.dart';
import '../l10n/tr.dart';

/// Perguntas de saúde antes de começar (baseadas no questionário PAR-Q+).
/// Qualquer "sim" pede liberação de um médico antes de treinar pesado.
List<String> get perguntasSaude => [
  tr('Algum médico já disse que você tem problema no coração ou pressão alta?'),
  tr('Você sente dor no peito em repouso, no dia a dia ou quando faz esforço?'),
  tr('Você perdeu o equilíbrio por tontura ou desmaiou nos últimos 12 meses?'),
  tr('Você tem alguma outra doença crônica diagnosticada (diabetes, asma, etc.)?'),
  tr('Você toma remédio de uso contínuo para alguma doença?'),
  tr('Você tem problema em osso, articulação ou músculo que piora com exercício?'),
  tr('Algum médico já disse que você só deve se exercitar com acompanhamento?'),
];
String get perguntaGestante => tr('Você está grávida ou teve bebê nos últimos 6 meses?');

Map<String, String> get nomesObjetivo => {'massa': tr('Ganhar massa muscular'), 'emagrecer': tr('Perder gordura'), 'saude': tr('Saúde e disposição')};

/// O plano calculado a partir da avaliação.
class Prescricao {
  final String objetivo;
  final int repMin, repMax, series, descansoSeg, cardioMin, cardioMax;
  final Map<int, String> semana;
  final int kcal, tmb, protMin, protMax;
  final double aguaL, imc;
  final bool liberacao, iniciante;

  /// Menor de 18: as faixas de IMC de adulto não valem.
  final bool menor;
  const Prescricao({
    required this.objetivo,
    required this.repMin,
    required this.repMax,
    required this.series,
    required this.descansoSeg,
    required this.cardioMin,
    required this.cardioMax,
    required this.semana,
    required this.kcal,
    required this.tmb,
    required this.protMin,
    required this.protMax,
    required this.aguaL,
    required this.imc,
    required this.liberacao,
    required this.iniciante,
    this.menor = false,
  });

  String get descansoTxt => descansoSeg >= 120 ? '${descansoSeg ~/ 60} min' : '$descansoSeg s';
  int get diasMusc => semana.values.where((t) => const ['A', 'B', 'C', 'CA', 'CB', 'CC'].contains(t)).length;
  int get diasCardio => semana.values.where((t) => t == 'cardio').length;

  String get imcTxt {
    if (menor) return tr('para menores de 18, avalie com um profissional pela curva de crescimento');
    if (imc < 18.5) return tr('abaixo do peso');
    if (imc < 25) return tr('peso adequado');
    if (imc < 30) return 'sobrepeso';
    return 'obesidade';
  }
}

/// Semana de treino. Musculação no máximo 3 dias (A, B, C) para começar;
/// os dias a mais viram cardio. Domingo é descanso. Em casa, os treinos são os sem equipamento.
Map<int, String> semanaPara(int dias, {bool casa = false}) {
  final s = {for (var i = 0; i < 7; i++) i: 'descanso'};
  final pre = casa ? 'C' : '';
  if (dias <= 2) {
    s[1] = '${pre}A';
    s[4] = '${pre}B';
  } else {
    s[1] = '${pre}A';
    s[3] = '${pre}B';
    s[5] = '${pre}C';
  }
  for (final dia in [6, 2, 4].take((dias - 3).clamp(0, 3))) {
    s[dia] = 'cardio';
  }
  return s;
}

/// Gasto em repouso (Mifflin-St Jeor).
int tmbDe(Perfil p) => (10 * p.pesoKg + 6.25 * p.alturaCm - 5 * p.idade + (p.sexo == 'f' ? -161 : 5)).round();

/// Fator de atividade padrão: 1-3 treinos/semana = leve, 3-5 = moderado, 6+ = muito ativo.
/// Um trabalho em pé ou ativo sobe um nível.
double fatorAtividade(Perfil p) {
  const niveis = [1.2, 1.375, 1.55, 1.725];
  var n = p.dias >= 6 ? 3 : (p.dias >= 3 ? 2 : 1);
  if (p.atividade != 'sentado') n = math.min(3, n + 1);
  return niveis[n];
}

Prescricao prescrever(Perfil p) {
  final iniciante = p.experiencia != 'intermediario';
  final liberacao = p.precisaLiberacao;
  final (repMin, repMax, descanso, cMin, cMax, protKg) = switch (p.objetivo) {
    'emagrecer' => (12, 15, 60, 30, 40, (1.8, 2.2)),
    'saude' => (12, 15, 75, 20, 30, (1.2, 1.6)),
    _ => (8, 12, 90, 20, 30, (1.6, 2.0)),
  };
  // Iniciante começa com menos séries; quem precisa de liberação médica fica no mínimo.
  final series = liberacao ? 2 : (iniciante ? 3 : (p.objetivo == 'massa' ? 4 : 3));

  final tmb = tmbDe(p), gasto = tmb * fatorAtividade(p);
  final ajuste = switch (p.objetivo) {
    'massa' => 1.10,
    'emagrecer' => 0.80,
    _ => 1.0,
  };
  final piso = p.sexo == 'f' ? 1200 : 1500;
  final kcal = math.max(piso, (gasto * ajuste / 50).round() * 50);

  final altM = p.alturaCm / 100;
  return Prescricao(
    objetivo: p.objetivo,
    repMin: repMin,
    repMax: repMax,
    series: series,
    descansoSeg: descanso,
    cardioMin: cMin,
    cardioMax: cMax,
    semana: semanaPara(p.dias, casa: p.emCasa),
    kcal: kcal,
    tmb: tmb,
    protMin: (p.pesoKg * protKg.$1 / 5).round() * 5,
    protMax: (p.pesoKg * protKg.$2 / 5).round() * 5,
    aguaL: (p.pesoKg * 0.035 * 10).round() / 10,
    imc: p.pesoKg / (altM * altM),
    liberacao: liberacao,
    iniciante: iniciante,
    menor: p.idade < 18,
  );
}

/// Carga de trabalho a partir de uma série de teste (kg × repetições feitas).
/// Estima a carga máxima pela fórmula de Epley e volta para a carga que permite
/// fazer `alvoReps` deixando `sobra` repetições na reserva. Arredonda para baixo em `passo` kg.
double? cargaDeTrabalho(double kgTeste, int repsTeste, int alvoReps, int sobra, {double passo = 1}) {
  if (kgTeste <= 0 || repsTeste < 1 || repsTeste > 20) return null;
  final max = kgTeste * (1 + repsTeste / 30);
  final alvo = max / (1 + (alvoReps + sobra) / 30);
  final r = (alvo / passo).floor() * passo;
  return r <= 0 ? passo : r;
}

/// Perfil ativo (definido pelo estado do app ao carregar ou salvar a avaliação).
Perfil? _perfil;
Prescricao? _rx;
Perfil? get perfilAtual => _perfil;
Prescricao? get rx => _rx;
set perfilAtual(Perfil? p) {
  _perfil = p;
  _rx = p == null ? null : prescrever(p);
}
