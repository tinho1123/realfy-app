import '../l10n/tr.dart';
import '../models/dia.dart';
import 'prescricao.dart';
import 'regras.dart';

/// Tamanho de um copo no controle de água.
const copoMl = 250;

/// Meta diária de água: 35 ml por kg de peso, mais 500 ml em dia de treino
/// (musculação ou cardio). Arredonda para copos de 250 ml.
int metaAguaMl(double? pesoKg, {bool treino = false}) {
  final base = (pesoKg ?? 70) * 35 + (treino ? 500 : 0);
  return ((base / copoMl).round() * copoMl).clamp(1500, 5000);
}

/// Meta do dia [k], com o último peso registrado até aquele dia (ou o da avaliação).
/// Assim uma pesagem nova não muda a meta de dias que já passaram.
int metaAguaDia(Map<String, Dia> dias, String k) {
  final peso = ultimoPeso(dias, ate: k)?.$2 ?? perfilAtual?.pesoKg;
  return metaAguaMl(peso, treino: tipoDo(dias, k) != 'descanso');
}

/// 2750 → "2,75 L"; 3000 → "3 L".
String fmtLitros(int ml) {
  final t = (ml / 1000).toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  return '${t.dec} L';
}
