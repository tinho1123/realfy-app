import 'dart:convert';

import 'package:http/http.dart' as http;

import '../screens/coach.dart' show coachUrl;
import '../l10n/tr.dart';

/// Motivos que a pessoa pode escolher ao denunciar uma resposta da IA.
Map<String, String> get motivosDenuncia => {
  'ofensiva': tr('Ofensiva ou inadequada'),
  'perigosa': tr('Perigosa para a saúde'),
  'errada': tr('Errada ou inventada'),
  'outro': tr('Outro motivo'),
};

/// Uma denúncia guardada no servidor (o dono vê a lista).
class DenunciaRecebida {
  final DateTime quando;
  final String onde, motivo, resposta, pergunta;
  const DenunciaRecebida(this.quando, this.onde, this.motivo, this.resposta, this.pergunta);

  factory DenunciaRecebida.fromJson(Map j) => DenunciaRecebida(
    DateTime.fromMillisecondsSinceEpoch((j['quando'] as num?)?.toInt() ?? 0),
    '${j['onde'] ?? ''}',
    '${j['motivo'] ?? ''}',
    '${j['resposta'] ?? ''}',
    '${j['pergunta'] ?? ''}',
  );
}

/// Denúncia de resposta da IA sem sair do app (regra da Google Play para apps com IA generativa).
/// A resposta denunciada vai para o servidor do Realfy, onde o dono revisa e ajusta as regras da IA.
class Denuncias {
  static Uri _url(String rota) {
    final u = Uri.parse(coachUrl);
    return u.replace(path: '${u.path.replaceAll(RegExp(r'/+$'), '')}/$rota');
  }

  static Map<String, dynamic> _json(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  /// Manda a denúncia. Erros viram texto para a tela.
  static Future<void> enviar(
    String credencial, {
    required String onde,
    required String motivo,
    required String resposta,
    String pergunta = '',
    http.Client? cliente,
  }) async {
    final http.Response r;
    try {
      r = await (cliente ?? http.Client())
          .post(
            _url('denunciar'),
            headers: {'content-type': 'application/json', 'authorization': credencial},
            body: jsonEncode({'onde': onde, 'motivo': motivo, 'resposta': resposta, 'pergunta': pergunta}),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw tr('Sem conexão. Tente denunciar de novo daqui a pouco.');
    }
    if (r.statusCode != 200) throw '${_json(r)['erro'] ?? tr('Não consegui enviar a denúncia agora. Tente de novo.')}';
  }

  /// Lista das denúncias recebidas (só com o código de acesso do dono).
  static Future<List<DenunciaRecebida>> listar(String credencial, {http.Client? cliente}) async {
    final http.Response r;
    try {
      r = await (cliente ?? http.Client())
          .post(_url('denuncias'), headers: {'content-type': 'application/json', 'authorization': credencial}, body: '{}')
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw tr('Sem conexão com o servidor do Realfy.');
    }
    final j = _json(r);
    if (r.statusCode != 200) throw '${j['erro'] ?? tr('Não consegui buscar as denúncias.')}';
    return [
      for (final d in (j['denuncias'] as List? ?? []))
        if (d is Map) DenunciaRecebida.fromJson(d),
    ];
  }
}
