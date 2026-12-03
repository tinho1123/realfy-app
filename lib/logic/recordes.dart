import '../models/dia.dart';

/// Recordes e evolução de carga. Só contam séries marcadas como feitas, com carga e repetições.

/// Força estimada (1 repetição máxima) pela fórmula de Epley, a mesma do teste de carga.
double forcaEstimada(double kg, int reps) => reps <= 1 ? kg : kg * (1 + reps / 30);

/// Resumo de um exercício em um dia de treino.
class SessaoEx {
  final String data;
  final double maxKg; // maior carga usada no dia
  final int repsNoMax; // mais repetições feitas com essa carga
  final double forca; // melhor força estimada do dia
  final double volume; // soma de carga × repetições
  final List<Serie> series;
  const SessaoEx(this.data, this.maxKg, this.repsNoMax, this.forca, this.volume, this.series);

  /// Esta sessão superou [o] em carga (mais peso, ou o mesmo peso com mais repetições)?
  bool superaCarga(SessaoEx o) => maxKg > o.maxKg || (maxKg == o.maxKg && repsNoMax > o.repsNoMax);
}

/// Séries válidas para recorde: feitas, com carga e repetições.
List<Serie> seriesValidas(List<Serie?>? st) => (st ?? []).whereType<Serie>().where((s) => s.ok && (s.kg ?? 0) > 0 && (s.reps ?? 0) > 0).toList();

SessaoEx? sessaoDe(String data, List<Serie?>? st) {
  final v = seriesValidas(st);
  if (v.isEmpty) return null;
  var maxKg = 0.0, reps = 0, forca = 0.0, volume = 0.0;
  for (final s in v) {
    final kg = s.kg!, r = s.reps!;
    if (kg > maxKg || (kg == maxKg && r > reps)) {
      maxKg = kg;
      reps = r;
    }
    final f = forcaEstimada(kg, r);
    if (f > forca) forca = f;
    volume += kg * r;
  }
  return SessaoEx(data, maxKg, reps, forca, volume, v);
}

/// Todas as sessões de uma variante (id do exercício), em ordem de data.
List<SessaoEx> sessoesDe(Map<String, Dia> dias, String id, {String? ate}) => [
  for (final x in dias.keys.toList()..sort())
    if (ate == null || x.compareTo(ate) <= 0) ?sessaoDe(x, dias[x]!.ex[id]),
];

/// Melhores marcas de um exercício. A primeira data em que cada marca foi atingida.
class Recordes {
  final SessaoEx carga, forca, volume;
  final SessaoEx primeira, ultima;
  final int sessoes;
  const Recordes(this.carga, this.forca, this.volume, this.primeira, this.ultima, this.sessoes);
}

Recordes? recordesDe(List<SessaoEx> ss) {
  if (ss.isEmpty) return null;
  var c = ss.first, f = ss.first, v = ss.first;
  for (final s in ss.skip(1)) {
    if (s.superaCarga(c)) c = s;
    if (s.forca > f.forca) f = s;
    if (s.volume > v.volume) v = s;
  }
  return Recordes(c, f, v, ss.first, ss.last, ss.length);
}

/// Um recorde batido num dia.
class RecordeNovo {
  final String id;
  final SessaoEx hoje;
  final SessaoEx antes; // melhor marca anterior
  final bool carga; // true = carga; false = só força estimada (mais repetições com peso menor)
  const RecordeNovo(this.id, this.hoje, this.antes, this.carga);
}

/// Recordes batidos no dia [k], comparando com todas as sessões anteriores.
/// A primeira vez que faz um exercício não conta como recorde.
List<RecordeNovo> recordesBatidos(Map<String, Dia> dias, String k) {
  final d = dias[k];
  if (d == null) return [];
  final out = <RecordeNovo>[];
  for (final id in d.ex.keys) {
    final hoje = sessaoDe(k, d.ex[id]);
    if (hoje == null) continue;
    final antes = recordesDe(sessoesDe(dias, id).where((s) => s.data.compareTo(k) < 0).toList());
    if (antes == null) continue;
    if (hoje.superaCarga(antes.carga)) {
      out.add(RecordeNovo(id, hoje, antes.carga, true));
    } else if (hoje.forca > antes.forca.forca + 0.05) {
      out.add(RecordeNovo(id, hoje, antes.forca, false));
    }
  }
  return out;
}
