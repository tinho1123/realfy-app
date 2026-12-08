import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/servicos/nuvem.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servidor de mentira com as mesmas regras do coach-server (mais novo ganha, revisão por gravação).
class NuvemFalsa {
  final regs = <String, (String?, int, int)>{}; // chave → (valor, t, rev)
  int rev = 0;
  bool apagada = false;

  ApiNuvem api(String sessao) => _Api(this);
}

class _Api implements ApiNuvem {
  final NuvemFalsa n;
  _Api(this.n);

  @override
  Future<RespostaBaixar> baixar(int desde) async {
    final l = n.regs.entries.where((e) => e.value.$3 > desde).toList()..sort((a, b) => a.value.$3.compareTo(b.value.$3));
    return RespostaBaixar([for (final e in l) RegistroNuvem(e.key, e.value.$1, e.value.$2)], n.rev, false);
  }

  @override
  Future<(int, int)> enviar(List<RegistroNuvem> regs) async {
    var aceitos = 0;
    for (final r in regs) {
      final atual = n.regs[r.chave];
      if (atual != null && atual.$2 >= r.t) continue;
      n.regs[r.chave] = (r.valor, r.t, ++n.rev);
      aceitos++;
    }
    return (n.rev, aceitos);
  }

  @override
  Future<void> sair() async {}

  @override
  Future<void> apagarConta() async {
    n.regs.clear();
    n.apagada = true;
  }
}

class _ApiQueCai extends _Api {
  _ApiQueCai(super.n);
  @override
  Future<RespostaBaixar> baixar(int desde) => throw const ErroNuvem('Sem internet agora. O backup tenta de novo depois.');
}

Future<SharedPreferences> _celular(Map<String, Object> valores) async {
  SharedPreferences.setMockInitialValues(valores);
  return SharedPreferences.getInstance();
}

void main() {
  test('chaves que vão para a nuvem', () {
    expect(sincronizavel('dia:2026-12-07'), isTrue);
    expect(sincronizavel('chat'), isTrue);
    expect(sincronizavel('cfg:perfil'), isTrue);
    expect(sincronizavel('cfg:codigo_coach'), isFalse);
    expect(sincronizavel('cfg:compras_tokens'), isFalse);
    expect(sincronizavel('nuvem:sessao'), isFalse);
  });

  test('sem login nada sobe, mas as mudanças ficam anotadas e sobem ao entrar', () async {
    final servidor = NuvemFalsa();
    final sp = await _celular({'dia:2026-12-01': '{"peso":80}', 'cfg:nome': 'Wellington', 'cfg:codigo_coach': 'segredo'});
    final sync = Sincronizador(sp, criarApi: servidor.api, espera: const Duration(hours: 1));
    final repo = RepositorioSincronizado(RepositorioLocal(), sync.marcar);
    await repo.salvarDia(Dia('2026-12-02')..pesoKg = 79.8);
    expect(await sync.sincronizar(), 0);
    expect(servidor.regs, isEmpty);

    await sync.conectar('sessao', 'eu@gmail.com');
    expect(sync.erro, isNull);
    expect(servidor.regs.keys, containsAll(['dia:2026-12-01', 'dia:2026-12-02', 'cfg:nome']));
    expect(servidor.regs.containsKey('cfg:codigo_coach'), isFalse);
    expect(sync.pendentes, 0);
    expect(sync.ultima, isNotNull);
  });

  test('celular novo: entrar traz os dados e o perfil da nuvem vale mais que o preenchido antes', () async {
    final servidor = NuvemFalsa();
    // Celular antigo sobe os dados.
    final spA = await _celular({'dia:2026-12-01': '{"peso":80}', 'cfg:nome': 'Wellington', 'cfg:perfil': '{"objetivo":"massa"}', 'cfg:apresentado': '1'});
    await Sincronizador(spA, criarApi: servidor.api).conectar('s1', 'eu@gmail.com');
    expect(servidor.regs.length, 4);

    // Celular novo: a pessoa já digitou um nome antes de entrar.
    final spB = await _celular({});
    final syncB = Sincronizador(spB, criarApi: servidor.api, espera: const Duration(hours: 1));
    final repoB = RepositorioSincronizado(RepositorioLocal(), syncB.marcar);
    await repoB.salvarConfig('nome', 'Well');
    var recarregou = 0;
    syncB.aoReceber = () async => recarregou++;
    final trouxe = await syncB.conectar('s2', 'eu@gmail.com');
    expect(trouxe, 4);
    expect(recarregou, 1);
    expect(spB.getString('cfg:nome'), 'Wellington');
    expect(spB.getString('cfg:apresentado'), '1');
    expect(spB.getString('dia:2026-12-01'), '{"peso":80}');
    expect(servidor.regs['cfg:nome']!.$1, 'Wellington');
  });

  test('dois celulares: a mudança mais nova ganha e a outra ponta recebe', () async {
    final servidor = NuvemFalsa();
    final spA = await _celular({});
    final a = Sincronizador(spA, criarApi: servidor.api, espera: const Duration(hours: 1));
    final repoA = RepositorioSincronizado(RepositorioLocal(), a.marcar);
    await a.conectar('s1', 'eu@gmail.com');
    await repoA.salvarDia(Dia('2026-12-07')..pesoKg = 81);
    await a.sincronizar();

    final spB = await _celular({});
    final b = Sincronizador(spB, criarApi: servidor.api, espera: const Duration(hours: 1));
    await b.conectar('s2', 'eu@gmail.com');
    expect(spB.getString('dia:2026-12-07'), contains('81'));

    // B muda depois; A recebe na próxima sincronização.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final repoB = RepositorioSincronizado(RepositorioLocal(), b.marcar);
    await repoB.salvarDia(Dia('2026-12-07')..pesoKg = 80.5);
    await b.sincronizar();
    expect(await a.sincronizar(), 1);
    expect(spA.getString('dia:2026-12-07'), contains('80.5'));
    // O que A mesmo subiu não volta como "novidade".
    expect(await a.sincronizar(), 0);
  });

  test('sem internet: guarda o erro, mantém a fila e não lança', () async {
    final servidor = NuvemFalsa();
    final sp = await _celular({'dia:2026-12-01': '{}'});
    final sync = Sincronizador(sp, criarApi: (_) => _ApiQueCai(servidor), espera: const Duration(hours: 1));
    await sync.conectar('s', 'eu@gmail.com');
    expect(sync.erro, contains('internet'));
    expect(sync.conectado, isTrue);
  });

  test('apagar conta limpa a nuvem e desconecta, mas mantém os dados no celular', () async {
    final servidor = NuvemFalsa();
    final sp = await _celular({'dia:2026-12-01': '{}'});
    final sync = Sincronizador(sp, criarApi: servidor.api);
    await sync.conectar('s', 'eu@gmail.com');
    await sync.apagarConta();
    expect(servidor.apagada, isTrue);
    expect(sync.conectado, isFalse);
    expect(sp.getString('dia:2026-12-01'), '{}');
  });

  test('sair, mudar o perfil sem conta e voltar na mesma conta: a mudança sobe, não se perde', () async {
    final servidor = NuvemFalsa();
    final sp = await _celular({'cfg:nome': 'Wellington'});
    final sync = Sincronizador(sp, criarApi: servidor.api, espera: const Duration(hours: 1));
    final repo = RepositorioSincronizado(RepositorioLocal(), sync.marcar);
    await sync.conectar('abc.s1', 'eu@gmail.com');
    await sync.desconectar();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.salvarConfig('nome', 'Well');
    await sync.conectar('abc.s2', 'eu@gmail.com');
    expect(sp.getString('cfg:nome'), 'Well');
    expect(servidor.regs['cfg:nome']!.$1, 'Well');
  });
}
