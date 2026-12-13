import '../models/dia.dart';
import '../l10n/tr.dart';

/// Uma medida corporal tirada com fita métrica, em centímetros.
class Medida {
  final String id, nome, comoMedir;
  const Medida(this.id, this.nome, this.comoMedir);
}

/// As medidas que o app acompanha, na ordem em que aparecem.
List<Medida> get medidas => [
  Medida('cintura', tr('Cintura'), tr('Na altura do umbigo, barriga relaxada, no fim de uma expiração normal.')),
  Medida('peito', tr('Peito'), tr('Na linha dos mamilos, braços soltos ao lado do corpo.')),
  Medida('braco', tr('Braço'), tr('Braço direito contraído (bíceps), na parte mais grossa.')),
  Medida('coxa', tr('Coxa'), tr('Coxa direita, no meio entre o quadril e o joelho, em pé e relaxado.')),
  Medida('quadril', tr('Quadril'), tr('Na parte mais larga do bumbum, pés juntos.')),
];

Medida? medidaPorId(String id) => medidas.where((m) => m.id == id).firstOrNull;

/// Valor aceito para uma medida (descarta erro de digitação, como 8 ou 800).
bool medidaValida(double? cm) => cm != null && cm >= 15 && cm <= 250;

/// Dias com a medida [id] anotada, em ordem: (data, cm).
List<(String, double)> pontosMedida(Map<String, Dia> dias, String id) => [
  for (final k in dias.keys.toList()..sort())
    if (dias[k]!.medidas[id] != null) (k, dias[k]!.medidas[id]!),
];

/// Datas em que alguma medida foi anotada, em ordem.
List<String> diasComMedidas(Map<String, Dia> dias) => (dias.keys.where((k) => dias[k]!.medidas.isNotEmpty).toList()..sort());

/// Diferença entre a última e a primeira vez que a medida foi anotada (nula com menos de 2).
double? variacaoMedida(Map<String, Dia> dias, String id) {
  final p = pontosMedida(dias, id);
  if (p.length < 2) return null;
  return ((p.last.$2 - p.first.$2) * 10).round() / 10;
}
