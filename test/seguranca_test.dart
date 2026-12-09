import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:realfy/servicos/cofre.dart';
import 'package:realfy/servicos/denuncia.dart';
import 'package:realfy/servicos/nuvem.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory pasta;
  setUp(() async => pasta = await Directory.systemTemp.createTemp('cofre'));
  tearDown(() => pasta.delete(recursive: true));

  test('cofre traz os segredos antigos do SharedPreferences e apaga de lá', () async {
    SharedPreferences.setMockInitialValues({
      'cfg:codigo_coach': 'segredo',
      'cfg:compras_tokens': '{"realfy_premium":"tok"}',
      'nuvem:sessao': 'abc.def',
      'cfg:nome': 'Wellington',
    });
    final sp = await SharedPreferences.getInstance();
    final cofre = await Cofre.abrir(sp, pasta: pasta);
    expect(cofre.ler('codigo_coach'), 'segredo');
    expect(cofre.ler('compras_tokens'), '{"realfy_premium":"tok"}');
    expect(cofre.ler('nuvem:sessao'), 'abc.def');
    // Saíram do SharedPreferences (que vai para o backup do Android); o resto fica.
    expect(sp.containsKey('cfg:codigo_coach'), isFalse);
    expect(sp.containsKey('cfg:compras_tokens'), isFalse);
    expect(sp.containsKey('nuvem:sessao'), isFalse);
    expect(sp.getString('cfg:nome'), 'Wellington');
    // E ficam no arquivo (excluído do backup).
    final arq = File('${pasta.path}/${Cofre.nomeArquivo}');
    expect(jsonDecode(await arq.readAsString())['codigo_coach'], 'segredo');
  });

  test('cofre grava, apaga e reabre do arquivo', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final a = await Cofre.abrir(sp, pasta: pasta);
    await a.gravar('codigo_coach', 'x1');
    await a.gravar('nuvem:sessao', 's');
    await a.gravar('nuvem:sessao', null);
    final b = await Cofre.abrir(sp, pasta: pasta);
    expect(b.ler('codigo_coach'), 'x1');
    expect(b.ler('nuvem:sessao'), isNull);
  });

  test('a sessão da nuvem fica no cofre, não no SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final cofre = Cofre.memoria();
    final sync = Sincronizador(sp, cofre: cofre, criarApi: (_) => _ApiSemRede(), espera: const Duration(hours: 1));
    await sync.conectar('conta.segredo', 'eu@gmail.com');
    expect(sync.conectado, isTrue);
    expect(cofre.ler('nuvem:sessao'), 'conta.segredo');
    expect(sp.getKeys().any((k) => sp.get(k).toString().contains('segredo')), isFalse);
    await sync.desconectar(avisarServidor: false);
    expect(sync.conectado, isFalse);
    expect(cofre.ler('nuvem:sessao'), isNull);
  });

  test('denúncia vai para /denunciar com a credencial e o motivo', () async {
    late http.Request pedido;
    final cliente = MockClient((r) async {
      pedido = r;
      return http.Response('{"ok":true}', 200);
    });
    await Denuncias.enviar('Bearer cod', onde: 'coach', motivo: 'perigosa', resposta: 'resposta ruim', pergunta: 'oi', cliente: cliente);
    expect(pedido.url.path, endsWith('/denunciar'));
    expect(pedido.headers['authorization'], 'Bearer cod');
    expect(jsonDecode(pedido.body), {'onde': 'coach', 'motivo': 'perigosa', 'resposta': 'resposta ruim', 'pergunta': 'oi'});
  });

  test('erro do servidor na denúncia vira texto para a tela', () async {
    final cliente = MockClient((_) async => http.Response.bytes(utf8.encode('{"erro":"Você já mandou muitas denúncias hoje."}'), 429));
    expect(
      () => Denuncias.enviar('Bearer cod', onde: 'coach', motivo: 'outro', resposta: 'x', cliente: cliente),
      throwsA('Você já mandou muitas denúncias hoje.'),
    );
  });
}

class _ApiSemRede implements ApiNuvem {
  @override
  Future<RespostaBaixar> baixar(int desde) => throw const ErroNuvem('sem rede');
  @override
  Future<(int, int)> enviar(List<RegistroNuvem> regs) => throw const ErroNuvem('sem rede');
  @override
  Future<void> sair() async {}
  @override
  Future<void> apagarConta() async {}
  @override
  Future<List<String>> vincular(String produto, String token) => throw const ErroNuvem('sem rede');
}
