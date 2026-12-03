import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/servicos/notificacoes.dart';

void main() {
  test('lembretes: padrão e ida e volta em JSON', () {
    final l = Lembretes.ler(null);
    expect([l.horaAcademia, l.horaDormir, l.horaPesagem], ['19:15', '22:20', '06:45']);
    expect(l.ativo && l.descanso, isTrue);
    final b = Lembretes.ler('{"ativo":false,"horaDormir":"23:00","fotos":false}');
    expect(b.ativo, isFalse);
    expect(b.horaDormir, '23:00');
    expect(b.fotos, isFalse);
    expect(b.academia, isTrue);
    expect(Lembretes.ler('lixo').horaAcademia, '19:15');
  });

  test('fotos do dia são salvas no JSON', () {
    final d = Dia('2026-12-13')..fotosArq['frente'] = '2026-12-13_frente_1.jpg';
    final back = Dia.fromJson(d.date, d.copia().toJson());
    expect(back.fotosArq, {'frente': '2026-12-13_frente_1.jpg'});
  });
}
