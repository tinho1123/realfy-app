import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/logic/prescricao.dart';
import 'package:realfy/models/perfil.dart';

Perfil _p({String objetivo = 'massa', String exp = 'nunca', int dias = 3, List<int> saude = const []}) => Perfil(
  objetivo: objetivo,
  sexo: 'm',
  idade: 27,
  pesoKg: 80,
  alturaCm: 180,
  experiencia: exp,
  dias: dias,
  atividade: 'sentado',
  saudeSim: saude,
  inicio: '2026-11-30',
);

void main() {
  test('massa: 8–12, calorias acima do gasto e proteína 1,6–2,0 g/kg', () {
    final r = prescrever(_p());
    expect([r.repMin, r.repMax], [8, 12]);
    expect(r.tmb, 1795);
    expect(r.kcal, 3050);
    expect([r.protMin, r.protMax], [130, 160]);
    expect(r.series, 3);
  });

  test('emagrecer: mais repetições, déficit e mais cardio', () {
    final r = prescrever(_p(objetivo: 'emagrecer', dias: 5));
    expect([r.repMin, r.repMax], [12, 15]);
    expect(r.kcal, lessThan(prescrever(_p(objetivo: 'saude', dias: 5)).kcal));
    expect(r.diasMusc, 3);
    expect(r.diasCardio, 2);
  });

  test('qualquer sim na saúde deixa o treino no mínimo', () {
    final r = prescrever(_p(exp: 'intermediario', saude: [0]));
    expect(r.liberacao, isTrue);
    expect(r.series, 2);
  });

  test('semana nunca passa de 3 dias de musculação e domingo é descanso', () {
    for (var d = 2; d <= 6; d++) {
      final s = semanaPara(d);
      expect(s.values.where((t) => t != 'descanso').length, d);
      expect(s.values.where((t) => ['A', 'B', 'C'].contains(t)).length, lessThanOrEqualTo(3));
      expect(s[0], 'descanso');
    }
  });

  test('carga de trabalho a partir do teste (Epley)', () {
    expect(cargaDeTrabalho(40, 12, 12, 3, passo: 2.5), 35);
    expect(cargaDeTrabalho(10, 15, 12, 2), 10);
    expect(cargaDeTrabalho(10, 25, 12, 2), isNull);
  });

  test('menor de 18 não recebe faixa de IMC de adulto', () {
    final p = _p()..idade = 16;
    expect(prescrever(p).imcTxt, contains('menores de 18'));
    expect(prescrever(_p()).imcTxt, 'peso adequado');
  });
}
