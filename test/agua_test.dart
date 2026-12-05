import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/logic/agua.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/servicos/notificacoes.dart';

void main() {
  test('meta de água: 35 ml/kg, +500 ml no treino, em copos de 250 ml', () {
    expect(metaAguaMl(80), 2750);
    expect(metaAguaMl(80, treino: true), 3250);
    expect(metaAguaMl(null), 2500);
    expect(metaAguaMl(30), 1500);
    expect(metaAguaMl(200, treino: true), 5000);
  });

  test('litros formatados', () {
    expect(fmtLitros(2750), '2,75 L');
    expect(fmtLitros(2500), '2,5 L');
    expect(fmtLitros(3000), '3 L');
    expect(fmtLitros(0), '0 L');
  });

  test('água do dia é salva no JSON', () {
    final d = Dia('2026-12-05')..aguaMl = 1250;
    expect(Dia.fromJson(d.date, d.toJson()).aguaMl, 1250);
    expect(Dia('2026-12-05').toJson().containsKey('agua'), isFalse);
  });

  test('lembrete de água ligado por padrão', () {
    expect(Lembretes.ler(null).agua, isTrue);
    expect(Lembretes.ler('{"agua":false}').agua, isFalse);
  });
}
