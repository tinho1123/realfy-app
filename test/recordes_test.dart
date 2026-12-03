import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/logic/recordes.dart';
import 'package:realfy/models/dia.dart';

Dia _dia(String data, List<(double, int, bool)> series) => Dia(data)..ex['supino'] = [for (final s in series) Serie(kg: s.$1, reps: s.$2, ok: s.$3)];

void main() {
  test('força estimada usa Epley', () {
    expect(forcaEstimada(60, 10), closeTo(80, 0.01));
    expect(forcaEstimada(100, 1), 100);
  });

  test('séries não marcadas como feitas não contam', () {
    final s = sessaoDe('2026-12-01', [Serie(kg: 50, reps: 10, ok: true), Serie(kg: 80, reps: 10), null])!;
    expect(s.maxKg, 50);
    expect(s.volume, 500);
  });

  test('primeiro treino não é recorde; mais peso ou mais repetições é', () {
    final dias = {
      '2026-12-01': _dia('2026-12-01', [(40, 10, true), (40, 9, true)]),
    };
    expect(recordesBatidos(dias, '2026-12-01'), isEmpty);

    dias['2026-12-03'] = _dia('2026-12-03', [(40, 12, true)]);
    final r = recordesBatidos(dias, '2026-12-03');
    expect(r.single.carga, isTrue);
    expect(r.single.antes.repsNoMax, 10);

    dias['2026-12-05'] = _dia('2026-12-05', [(42.5, 8, true)]);
    expect(recordesBatidos(dias, '2026-12-05').single.hoje.maxKg, 42.5);

    // Peso menor, mas mais repetições: só força estimada.
    dias['2026-12-08'] = _dia('2026-12-08', [(40, 15, true)]);
    final f = recordesBatidos(dias, '2026-12-08').single;
    expect(f.carga, isFalse);

    // Treino abaixo do melhor não gera recorde.
    dias['2026-12-10'] = _dia('2026-12-10', [(40, 8, true)]);
    expect(recordesBatidos(dias, '2026-12-10'), isEmpty);

    final rec = recordesDe(sessoesDe(dias, 'supino'))!;
    expect(rec.carga.data, '2026-12-05');
    expect(rec.sessoes, 5);
  });
}
