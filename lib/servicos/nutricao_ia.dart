import 'dart:convert';

import 'package:http/http.dart' as http;

import '../screens/coach.dart' show coachUrl;
import '../l10n/tr.dart';

/// Resposta do servidor do "Monte sua nutrição".
class RespostaNutricao {
  final Map<String, dynamic>? plano;
  final Map<String, int>? restantes;
  const RespostaNutricao(this.plano, this.restantes);
}

/// Fala com a rota /nutricao do servidor do coach (a IA monta o plano; o limite mensal fica no servidor).
class NutricaoIA {
  static Uri get _url {
    final u = Uri.parse(coachUrl);
    return u.replace(path: '${u.path.replaceAll(RegExp(r'/+$'), '')}/nutricao');
  }

  /// Confere o código de acesso no servidor sem gastar IA (pergunta só o saldo do mês).
  /// true = código certo, false = errado, null = não deu para conferir (sem internet ou sem servidor).
  static Future<bool?> conferirCodigo(String codigo, {http.Client? cliente}) async {
    if (coachUrl.isEmpty) return null;
    try {
      final r = await (cliente ?? http.Client())
          .post(_url, headers: {'content-type': 'application/json', 'authorization': 'Bearer $codigo'}, body: jsonEncode({'tipo': 'saldo'}))
          .timeout(const Duration(seconds: 20));
      if (r.statusCode == 200) return true;
      if (r.statusCode == 401) return false;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Map<String, int>? _restantes(Object? v) =>
      v is Map ? {'gerar': (v['gerar'] as num?)?.toInt() ?? 0, 'ajustar': (v['ajustar'] as num?)?.toInt() ?? 0} : null;

  /// [corpo]: {tipo: saldo|gerar|ajustar, metas, perfil, prefs, plano?, pedido?}. Erros viram texto para a tela.
  static Future<RespostaNutricao> pedir(String credencial, Map<String, dynamic> corpo, {http.Client? cliente}) async {
    final http.Response r;
    try {
      r = await (cliente ?? http.Client())
          .post(_url, headers: {'content-type': 'application/json', 'authorization': credencial}, body: jsonEncode({...corpo, 'idioma': idiomaServidor}))
          .timeout(const Duration(seconds: 90));
    } catch (_) {
      throw tr('Sem conexão com o servidor do Realfy. Tente de novo.');
    }
    Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      j = {};
    }
    if (r.statusCode == 401) throw tr('Código de acesso errado. Confira na aba Coach.');
    if (r.statusCode != 200) {
      throw RespostaNutricaoErro('${j['erro'] ?? tr('Não consegui montar o plano agora. Tente de novo.')}', _restantes(j['restantes']));
    }
    return RespostaNutricao(j['plano'] is Map ? Map<String, dynamic>.from(j['plano']) : null, _restantes(j['restantes']));
  }
}

/// Erro com o saldo do mês junto (ex.: limite atingido), para a tela atualizar os botões.
class RespostaNutricaoErro {
  final String mensagem;
  final Map<String, int>? restantes;
  const RespostaNutricaoErro(this.mensagem, this.restantes);
  @override
  String toString() => mensagem;
}
