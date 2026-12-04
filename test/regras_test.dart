import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/logic/regras.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/screens/catalogo.dart';
import 'package:realfy/util/datas.dart';
import 'package:realfy/widgets/musculos.dart';
import 'package:realfy/widgets/video_exercicio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Plano.carregar);

  test('datas e sono', () {
    expect(addDays('2026-11-30', 1), '2026-12-01');
    expect(diaSemana('2026-11-30'), 1); // segunda
    expect(horasSono('22:45', '06:45'), 8);
    expect(fmtH(7.5), '7h30');
    expect(fmtKg(42.5), '42,5');
    expect(num_('79,4'), 79.4);
  });

  test('plano: semana do ciclo e séries', () {
    expect(semanaCiclo('2026-11-16'), 1);
    expect(semanaCiclo('2026-11-30'), 3);
    expect(nSeries('2-3', '2026-11-20'), 2);
    expect(nSeries('2-3', '2026-11-30'), 3);
    expect(tipoDo({}, '2026-11-30'), 'A');
    expect(tipoDo({}, '2026-11-29'), 'descanso');
  });

  test('progressão: só sobe carga ao bater o topo da faixa', () {
    final ex = plano.treinos['A']!.ex.first, v = ex.v.first;
    final dias = {
      '2026-11-23': Dia('2026-11-23')..ex[v.id] = [Serie(kg: 40, reps: 12), Serie(kg: 40, reps: 12)],
    };
    final uv = ultimaVez(dias, v.id, '2026-11-30');
    expect(uv?.k, '2026-11-23');
    expect(sugestao(ex, v, uv, '2026-11-30'), contains('Pode subir'));
    // semana 7 (28/12): manter as cargas, mesmo batendo o topo
    expect(sugestao(ex, v, uv, '2026-12-28'), contains('manter'));
    dias['2026-11-23']!.ex[v.id] = [Serie(kg: 40, reps: 10), Serie(kg: 40, reps: 7)];
    expect(sugestao(ex, v, ultimaVez(dias, v.id, '2026-11-30'), '2026-11-30'), contains('abaixo de 8'));
  });

  test('fotos: sempre existe uma próxima data', () {
    final ds = fotoDatas('2030-06-01');
    expect(ds.any((x) => x.compareTo('2030-06-01') >= 0), isTrue);
    expect(ds.first, '2026-12-13');
  });

  test('JSON do dia ida e volta', () {
    final d = Dia('2026-11-30')
      ..tipo = 'A'
      ..pesoKg = 79.4
      ..refeicoes.add(Refeicao(id: '1', hora: '09:00', desc: '3 ovos', prot: 18))
      ..pulados.add('supino-barra')
      ..alongFeitos.add('peito');
    final back = Dia.fromJson(d.date, d.toJson());
    expect(back.pesoKg, 79.4);
    expect(back.proteina, 18);
    expect(back.tipo, 'A');
    expect(back.pulados, ['supino-barra']);
    expect(back.alongFeitos, ['peito']);
    expect(Dia.fromJson(d.date, back.copia().toJson()).pulados, ['supino-barra']);
  });

  test('troca de equipamento: lembra a última escolha e todo exercício tem alternativa', () {
    final ex = plano.treinos['B']!.ex.firstWhere((e) => e.k == 'legpress');
    expect(variante({}, ex, '2026-12-07').id, 'leg-press');
    final dias = {'2026-12-02': Dia('2026-12-02')..variante['legpress'] = 'hack'};
    expect(variante(dias, ex, '2026-12-07').id, 'hack');
    expect(variante(dias, ex, '2026-12-01').id, 'leg-press'); // escolha futura não vale para trás
    dias['2026-12-07'] = Dia('2026-12-07')..variante['legpress'] = 'leg-horizontal';
    expect(variante(dias, ex, '2026-12-07').id, 'leg-horizontal');

    final ids = <String>{};
    for (final t in ['A', 'B', 'C']) {
      for (final e in plano.treinos[t]!.ex) {
        if (e.k != 'prancha') expect(e.v.length, greaterThan(1), reason: e.k);
        for (final v in e.v) {
          expect(ids.add(v.id), isTrue, reason: 'id repetido: ${v.id}');
          if (v.inc != null) expect(plano.incrementos[v.inc], isNotNull, reason: v.id);
          final m = v.musculos ?? e.musculos;
          expect(m?.p, isNotEmpty, reason: 'sem músculos: ${v.id}');
          for (final k in [...m!.p, ...m.s]) {
            expect(nomesMusculos.containsKey(k), isTrue, reason: 'músculo desconhecido $k em ${v.id}');
          }
        }
      }
    }
  });

  test('link do YouTube vira id do vídeo', () {
    expect(CartaoVideo.deLink('https://youtube.com/shorts/DLTiRnBWbR0?is=zdsDLpnL1xklOeYG'), 'DLTiRnBWbR0|s');
    expect(CartaoVideo.deLink('https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=3'), 'dQw4w9WgXcQ');
    expect(CartaoVideo.deLink('https://youtu.be/dQw4w9WgXcQ'), 'dQw4w9WgXcQ');
    expect(CartaoVideo.deLink('qualquer coisa'), isNull);
    expect(CartaoVideo.ler('DLTiRnBWbR0|s'), ('DLTiRnBWbR0', true));
  });

  test('catálogo: todos os exercícios com pelo menos um grupo muscular principal', () {
    final itens = itensCatalogo();
    expect(itens.length, greaterThan(60));
    for (final x in itens) {
      expect(x.grupos(), isNotEmpty, reason: x.v.id);
    }
    expect(itens.where((x) => x.grupos().contains('Peito')).map((x) => x.v.id), contains('supino-barra'));
  });
}
