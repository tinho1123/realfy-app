import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/coach.dart' show coachUrl;
import 'cofre.dart';
import '../l10n/tr.dart';

/// ID do cliente OAuth "Aplicativo da Web" do Google Cloud (o mesmo de GOOGLE_CLIENT_ID no servidor).
/// Não é segredo (a Google o mostra a qualquer app que pede login). Dá para trocar na compilação
/// com `--dart-define=GOOGLE_WEB_CLIENT_ID=...` (variável de mesmo nome no GitHub Actions).
const _clienteWebPadrao = '162220225027-4m11dv8e29nnafgff2or2odk6dkaef1o.apps.googleusercontent.com';
const _clienteWebDefinido = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
const googleWebClientId = _clienteWebDefinido == '' ? _clienteWebPadrao : _clienteWebDefinido;

/// O login só aparece com o servidor e o cliente Google configurados nesta versão.
bool get loginDisponivel => coachUrl.isNotEmpty && googleWebClientId.isNotEmpty;

/// Configurações que vão para a nuvem. Ficam de fora: código de acesso do coach,
/// compras (a Google Play devolve sozinha) e marcas internas do celular.
const configsNaNuvem = {
  'nome',
  'tema',
  'apresentado',
  'passos',
  'perfil',
  'modo_refeicao',
  'lembretes',
  'videos',
  'nutricao_plano',
  'nutricao_prefs',
  'cardapio',
  'treinos',
  'semana',
};

/// Chaves do celular (as mesmas do RepositorioLocal) que entram na sincronização.
bool sincronizavel(String chave) =>
    RegExp(r'^dia:\d{4}-\d{2}-\d{2}$').hasMatch(chave) || chave == 'chat' || (chave.startsWith('cfg:') && configsNaNuvem.contains(chave.substring(4)));

/// Um registro como vai e volta do servidor: chave, JSON (null = apagado) e hora da mudança (ms).
class RegistroNuvem {
  final String chave;
  final String? valor;
  final int t;
  const RegistroNuvem(this.chave, this.valor, this.t);
  Map<String, dynamic> toJson() => {'chave': chave, 'valor': valor, 't': t};
  factory RegistroNuvem.fromJson(Map j) => RegistroNuvem('${j['chave']}', j['valor'] as String?, (j['t'] as num).toInt());
}

class RespostaBaixar {
  final List<RegistroNuvem> registros;
  final int rev;
  final bool mais;

  /// Produtos comprados ligados a esta conta que valem agora (nulo = servidor antigo, não informou).
  final List<String>? produtos;
  const RespostaBaixar(this.registros, this.rev, this.mais, {this.produtos});
}

List<String>? _produtos(Object? v) => v is List ? [for (final x in v) '$x'] : null;

/// Conversa com o servidor (rotas /conta/*). Separado para dar para testar sem internet.
abstract class ApiNuvem {
  Future<RespostaBaixar> baixar(int desde);

  /// Devolve (revisão atual do servidor, quantos registros foram aceitos).
  Future<(int, int)> enviar(List<RegistroNuvem> regs);
  Future<void> sair();

  /// Liga uma compra da Play a esta conta. Devolve os produtos ligados que valem agora.
  Future<List<String>> vincular(String produto, String token);
  Future<void> apagarConta();
}

/// Erro com mensagem pronta para mostrar. [sessaoTerminou] = precisa entrar de novo.
class ErroNuvem implements Exception {
  final String msg;
  final bool sessaoTerminou;
  const ErroNuvem(this.msg, {this.sessaoTerminou = false});
  @override
  String toString() => msg;
}

class ApiNuvemHttp implements ApiNuvem {
  final String sessao;
  final http.Client _c;
  ApiNuvemHttp(this.sessao, {http.Client? cliente}) : _c = cliente ?? http.Client();

  static Uri url(String rota) {
    final u = Uri.parse(coachUrl);
    return u.replace(path: '${u.path.replaceAll(RegExp(r'/+$'), '')}/conta/$rota');
  }

  static Future<Map<String, dynamic>> post(http.Client c, String rota, Map<String, dynamic> corpo, {String? sessao}) async {
    http.Response r;
    try {
      r = await c
          .post(url(rota), headers: {'content-type': 'application/json', if (sessao != null) 'authorization': tr('Conta {0}', [sessao])}, body: jsonEncode(corpo))
          .timeout(const Duration(seconds: 40));
    } on TimeoutException {
      throw ErroNuvem(tr('O servidor demorou para responder. Tente de novo.'));
    } catch (_) {
      throw ErroNuvem(tr('Sem internet agora. O backup tenta de novo depois.'));
    }
    Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      j = {};
    }
    if (r.statusCode == 401) throw ErroNuvem('${j['erro'] ?? tr('Entre com a sua conta Google de novo.')}', sessaoTerminou: sessao != null);
    if (r.statusCode != 200) throw ErroNuvem('${j['erro'] ?? tr('O servidor não respondeu (erro {0}).', [r.statusCode])}');
    return j;
  }

  /// Troca o ID token da Google por uma sessão do Realfy: (sessão, e-mail, nome da conta Google).
  static Future<(String, String, String)> entrar(String idToken, {http.Client? cliente}) async {
    final j = await post(cliente ?? http.Client(), 'entrar', {'idToken': idToken});
    return ('${j['sessao']}', '${j['email']}', '${j['nome'] ?? ''}');
  }

  @override
  Future<RespostaBaixar> baixar(int desde) async {
    final j = await post(_c, 'baixar', {'desde': desde}, sessao: sessao);
    final regs = [for (final x in (j['registros'] as List? ?? [])) RegistroNuvem.fromJson(x as Map)];
    return RespostaBaixar(regs, (j['rev'] as num?)?.toInt() ?? desde, j['mais'] == true, produtos: _produtos(j['produtos']));
  }

  @override
  Future<(int, int)> enviar(List<RegistroNuvem> regs) async {
    final j = await post(_c, 'enviar', {'registros': regs.map((r) => r.toJson()).toList()}, sessao: sessao);
    return ((j['rev'] as num?)?.toInt() ?? 0, (j['aceitos'] as num?)?.toInt() ?? 0);
  }

  @override
  Future<void> sair() => post(_c, 'sair', {}, sessao: sessao);

  @override
  Future<List<String>> vincular(String produto, String token) async =>
      _produtos((await post(_c, 'vincular', {'produto': produto, 'token': token}, sessao: sessao))['produtos']) ?? [];

  @override
  Future<void> apagarConta() => post(_c, 'apagar', {}, sessao: sessao);
}

/// Login com a conta Google do celular (Credential Manager do Android).
class LoginGoogle {
  static Future<void>? _iniciado;

  /// Nome que aparece na conta Google escolhida no último login (reserva, se o servidor não mandar o nome).
  static String ultimoNome = '';

  static Future<void> _iniciar() => _iniciado ??= GoogleSignIn.instance.initialize(serverClientId: googleWebClientId);

  /// Abre a escolha de conta e devolve o ID token. Null = a pessoa cancelou.
  static Future<String?> idToken() async {
    await _iniciar();
    try {
      final conta = await GoogleSignIn.instance.authenticate();
      ultimoNome = conta.displayName ?? '';
      return conta.authentication.idToken;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw ErroNuvem(tr('Não deu para entrar com o Google ({0}).', [e.code.name]));
    }
  }

  static Future<void> esquecer() async {
    try {
      await _iniciar();
      await GoogleSignIn.instance.disconnect();
    } catch (_) {}
  }
}

/// Backup automático: guarda o que mudou no celular e troca com a nuvem.
///
/// Regras:
/// - Cada chave (um dia, o chat, uma configuração) vale inteira; ganha a mudança mais nova.
/// - Na primeira sincronização de um celular, as configurações da nuvem ganham das do celular
///   (assim, num celular novo, o perfil e o plano voltam como estavam). Os dias seguem "mais novo ganha".
/// - Sem login nada sai do celular; as mudanças ficam anotadas e sobem quando a pessoa entrar.
class Sincronizador extends ChangeNotifier with WidgetsBindingObserver {
  final SharedPreferences sp;

  /// Monta a conversa com o servidor para uma sessão (troque nos testes).
  final ApiNuvem Function(String sessao) criarApi;

  /// Chamado quando a nuvem trouxe dados novos (o app recarrega a tela).
  Future<void> Function()? aoReceber;

  final Duration espera;

  /// A sessão (segredo) fica no cofre, fora do backup do Android.
  final Cofre cofre;

  Sincronizador(this.sp, {ApiNuvem Function(String sessao)? criarApi, this.espera = const Duration(seconds: 20), Cofre? cofre})
    : criarApi = criarApi ?? ((s) => ApiNuvemHttp(s)),
      cofre = cofre ?? Cofre.memoria();

  static const _kSessao = 'nuvem:sessao', _kEmail = 'nuvem:email', _kRev = 'nuvem:rev', _kFeita = 'nuvem:feita';
  static const _kPend = 'nuvem:pend', _kTempos = 'nuvem:tempos', _kUltima = 'nuvem:ultima', _kConectadoEm = 'nuvem:conectado_em', _kConta = 'nuvem:conta';
  static const _kProdutos = 'nuvem:produtos';

  bool sincronizando = false;
  String? erro;
  Timer? _timer;
  Future<int>? _rodando;

  String? get email => sp.getString(_kEmail);
  bool get conectado => cofre.ler(_kSessao) != null;

  /// Sessão da conta logada (vai no "Authorization: Conta ..." das rotas da IA).
  String? get sessao => cofre.ler(_kSessao);

  /// Id da conta logada (vai gravado nas compras da Play).
  String? get contaId => sessao?.split('.').first;

  /// Produtos comprados ligados à conta logada que valem agora (o servidor confere com a Google).
  Set<String> get produtosConta => conectado ? (sp.getStringList(_kProdutos) ?? const []).toSet() : const {};

  Future<void> _guardarProdutos(List<String> ps) async {
    if ((sp.getStringList(_kProdutos) ?? const []).toSet().containsAll(ps) && ps.toSet().containsAll(produtosConta)) return;
    await sp.setStringList(_kProdutos, ps);
    notifyListeners();
  }

  /// Liga uma compra da Play à conta logada. Devolve uma mensagem de erro, ou null se deu certo.
  Future<String?> vincular(String produto, String token) async {
    final s = sessao;
    if (s == null || token.isEmpty) return null;
    try {
      await _guardarProdutos(await criarApi(s).vincular(produto, token));
      return null;
    } on ErroNuvem catch (e) {
      return e.msg;
    } catch (_) {
      return tr('Não consegui ligar a compra à sua conta agora. Abra o app de novo com internet.');
    }
  }

  DateTime? get ultima => DateTime.tryParse(sp.getString(_kUltima) ?? '');
  int get pendentes => _pend.length;

  Map<String, int> _mapa(String k) {
    try {
      return Map<String, int>.from(jsonDecode(sp.getString(k) ?? '{}') as Map);
    } catch (_) {
      return {};
    }
  }

  Map<String, int> get _pend => _mapa(_kPend);
  Map<String, int> get _tempos => _mapa(_kTempos);

  /// O repositório chama isto depois de gravar [chave] no celular.
  Future<void> marcar(String chave) async {
    if (!sincronizavel(chave)) return;
    final t = DateTime.now().millisecondsSinceEpoch;
    final pend = _pend..[chave] = t;
    final tempos = _tempos..[chave] = t;
    await sp.setString(_kPend, jsonEncode(pend));
    await sp.setString(_kTempos, jsonEncode(tempos));
    if (conectado) {
      _timer?.cancel();
      _timer = Timer(espera, () => sincronizar());
    }
  }

  /// Entrou com a conta: guarda a sessão e faz a primeira troca com a nuvem.
  Future<int> conectar(String sessao, String email) async {
    // Mesma conta que já usou este celular: continua de onde parou (as mudanças feitas
    // enquanto estava fora da conta sobem normalmente). Conta nova: primeira sincronização.
    final conta = sessao.split('.').first;
    if (sp.getString(_kConta) != conta) {
      await sp.remove(_kRev);
      await sp.remove(_kFeita);
      await sp.setInt(_kConectadoEm, DateTime.now().millisecondsSinceEpoch);
    }
    await sp.setString(_kConta, conta);
    await cofre.gravar(_kSessao, sessao);
    await sp.setString(_kEmail, email);
    notifyListeners();
    return sincronizar();
  }

  /// Sai da conta. Os dados continuam no celular (e a marca de qual conta foi, para voltar sem perder nada).
  Future<void> desconectar({bool avisarServidor = true}) async {
    final s = cofre.ler(_kSessao);
    _timer?.cancel();
    if (s != null && avisarServidor) {
      try {
        await criarApi(s).sair();
      } catch (_) {}
    }
    await cofre.gravar(_kSessao, null);
    for (final k in [_kEmail, _kUltima, _kProdutos]) {
      await sp.remove(k);
    }
    erro = null;
    notifyListeners();
  }

  /// Apaga a conta e tudo o que está na nuvem. O celular continua com os dados.
  Future<void> apagarConta() async {
    final s = cofre.ler(_kSessao);
    if (s == null) return;
    await criarApi(s).apagarConta();
    await desconectar(avisarServidor: false);
    // A conta sumiu da nuvem: se entrar de novo, tudo sobe como na primeira vez.
    for (final k in [_kConta, _kRev, _kFeita, _kConectadoEm]) {
      await sp.remove(k);
    }
  }

  /// Troca com a nuvem. Devolve quantas chaves mudaram no celular. Nunca lança erro: guarda em [erro].
  Future<int> sincronizar() {
    if (!conectado) return Future.value(0);
    _timer?.cancel();
    return _rodando ??= _sincronizar().whenComplete(() => _rodando = null);
  }

  Future<int> _sincronizar() async {
    final api = criarApi(cofre.ler(_kSessao)!);
    sincronizando = true;
    notifyListeners();
    var mudou = 0;
    try {
      var rev = sp.getInt(_kRev) ?? 0;
      final primeira = sp.getBool(_kFeita) != true;
      final conectadoEm = sp.getInt(_kConectadoEm) ?? 0;

      // 1) Baixa o que mudou na nuvem. Lê os tempos de novo a cada página: a pessoa pode
      //    registrar algo enquanto baixa, e isso não pode ser apagado pelo que vem da nuvem.
      final daNuvem = <String>{};
      while (true) {
        final r = await api.baixar(rev);
        if (r.produtos != null) await _guardarProdutos(r.produtos!);
        final pend = _pend, tempos = _tempos;
        final aplicados = <String, int>{};
        for (final reg in r.registros) {
          if (!sincronizavel(reg.chave)) continue;
          daNuvem.add(reg.chave);
          final local = tempos[reg.chave] ?? 0;
          // Num celular novo, o perfil e o plano da nuvem valem mais que o que foi preenchido antes do login.
          final antesDoLogin = (pend[reg.chave] ?? 0) <= conectadoEm;
          final nuvemGanha = (primeira && reg.chave.startsWith('cfg:') && antesDoLogin) || reg.t > local;
          if (!nuvemGanha) continue;
          reg.valor == null ? await sp.remove(reg.chave) : await sp.setString(reg.chave, reg.valor!);
          aplicados[reg.chave] = reg.t;
          mudou++;
        }
        // Junta com o estado mais recente (algo pode ter sido registrado no meio).
        final pendAgora = _pend, temposAgora = _tempos;
        aplicados.forEach((k, t) {
          temposAgora[k] = t;
          if ((pendAgora[k] ?? 0) <= (pend[k] ?? 0)) pendAgora.remove(k);
        });
        await sp.setString(_kTempos, jsonEncode(temposAgora));
        await sp.setString(_kPend, jsonEncode(pendAgora));
        rev = r.rev;
        await sp.setInt(_kRev, rev);
        if (!r.mais) break;
      }

      // 2) Na primeira vez, tudo o que só existe no celular também sobe.
      if (primeira) {
        final agora = DateTime.now().millisecondsSinceEpoch;
        final pend = _pend, tempos = _tempos;
        for (final k in sp.getKeys().where(sincronizavel)) {
          if (!daNuvem.contains(k) && !pend.containsKey(k)) pend[k] = tempos[k] ?? agora;
        }
        await sp.setString(_kPend, jsonEncode(pend));
      }

      // 3) Sobe as mudanças do celular, em partes.
      final pend = _pend;
      final chaves = pend.keys.toList();
      for (var i = 0; i < chaves.length; i += 200) {
        final parte = chaves.skip(i).take(200).toList();
        final regs = [for (final k in parte) RegistroNuvem(k, sp.getString(k), pend[k]!)];
        final (revServidor, aceitos) = await api.enviar(regs);
        // Se ninguém mais gravou no meio, já estamos em dia com a nuvem (não baixa de volta o que subiu).
        if (revServidor - aceitos == rev) {
          rev = revServidor;
          await sp.setInt(_kRev, rev);
        }
        // Tira da fila só o que não mudou de novo enquanto subia.
        final agoraPend = _pend;
        for (final r in regs) {
          if (agoraPend[r.chave] == r.t) agoraPend.remove(r.chave);
        }
        await sp.setString(_kPend, jsonEncode(agoraPend));
      }
      await sp.setBool(_kFeita, true);
      await sp.setString(_kUltima, DateTime.now().toIso8601String());
      erro = null;
    } on ErroNuvem catch (e) {
      if (e.sessaoTerminou) await desconectar(avisarServidor: false);
      erro = e.msg;
    } catch (e) {
      erro = tr('Falha no backup: {0}', [e]);
    }
    sincronizando = false;
    notifyListeners();
    if (mudou > 0) await aoReceber?.call();
    return mudou;
  }

  /// Sobe as mudanças ao sair do app e busca as novidades ao voltar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.resumed) sincronizar();
  }
}
