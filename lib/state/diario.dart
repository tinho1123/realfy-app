import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/repositorio.dart';
import '../data/alimentos.dart';
import '../l10n/tr.dart';
import '../logic/cardapio_semana.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../models/perfil.dart';
import '../models/treino_personalizado.dart';
import '../servicos/cofre.dart';
import '../servicos/compras.dart';
import '../servicos/notificacoes.dart';
import '../servicos/nuvem.dart';
import '../util/datas.dart';

/// Estado do app: todos os dias registrados + chat. As telas escutam este objeto.
class Diario extends ChangeNotifier {
  final Repositorio repo;
  final Loja loja;

  /// Backup na nuvem (login com Google). Nulo nos testes que não usam.
  final Sincronizador? nuvem;

  /// Segredos (código do dono, tokens das compras): fora do backup do Android.
  final Cofre cofre;
  Diario(this.repo, {Loja? loja, this.nuvem, Cofre? cofre}) : loja = loja ?? LojaTeste(), cofre = cofre ?? Cofre.memoria() {
    // Os produtos ligados à conta mudam numa sincronização (comprou em outro celular, assinatura venceu).
    nuvem?.addListener(_contaMudou);
  }

  String _produtosVistos = '';
  bool _conectadoVisto = false;
  void _contaMudou() {
    // Acabou de entrar na conta: liga as compras da Play que já estavam neste celular.
    final conectado = nuvem?.conectado == true;
    if (conectado && !_conectadoVisto) vincularCompras();
    _conectadoVisto = conectado;
    final agora = '${nuvem?.conectado}${nuvem?.produtosConta}';
    if (agora != _produtosVistos) {
      _produtosVistos = agora;
      notifyListeners();
    }
  }

  /// Com login (nuvem), as compras valem pela conta Google logada (ligadas no servidor), não pelo celular:
  /// fora da conta, nada de compra vale. Sem nuvem (testes, versões sem login), vale o celular.
  bool get _pelaConta => nuvem != null;

  /// O que está liberado por compra: pela conta logada, ou pelo celular sem login (versões antigas e testes).
  /// Liberações do modo de teste (sem token da Play) continuam valendo neste celular.
  Set<String> get _direitos => _pelaConta
      ? {
          ...nuvem!.produtosConta,
          for (final p in compras)
            if ((tokens[p] ?? '').isEmpty) p,
        }
      : compras;

  Map<String, Dia> dias = {};
  List<ChatMsg> chat = [];
  String? codigoCoach;

  /// Perfil e preferências (salvos no celular).
  String? nome;
  String tema = 'sistema'; // sistema, claro, escuro
  String idioma = 'auto'; // auto (idioma do celular), pt, en, es
  bool apresentado = false;

  /// Primeiros passos marcados à mão (ex.: 'lembretes', 'dispensado').
  Set<String> passos = {};

  /// Avaliação inicial (triagem). Nula até a pessoa responder.
  Perfil? perfil;

  /// Preferências de lembretes no celular.
  Lembretes lembretes = Lembretes();

  /// Vídeos do YouTube escolhidos pela pessoa: id da variante → id do vídeo.
  Map<String, String> videos = {};

  /// Último jeito escolhido para registrar refeição por foto: lista (sem IA) ou ia.
  String modoRefeicao = 'lista';

  /// Treinos montados pela pessoa (id → treino), na ordem em que foram criados.
  Map<String, TreinoPersonalizado> treinos = {};

  /// Semana configurada pela pessoa (0 = domingo … 6 = sábado → tipo). Nula = semana do plano.
  Map<int, String>? semana;

  /// Produtos comprados (compras únicas e a assinatura premium), guardados no celular.
  Set<String> compras = {};

  /// Token da Google Play de cada produto comprado (vazio nas liberações do modo de teste).
  /// O servidor do coach confere esse token com a Google antes de usar a IA.
  Map<String, String> tokens = {};

  /// Plano alimentar gerado pelo "Monte sua nutrição" (JSON do servidor) e quando foi gerado.
  Map<String, dynamic>? planoNutricao;
  String? planoNutricaoEm;

  /// Respostas do formulário do "Monte sua nutrição" (para não digitar de novo).
  Map<String, dynamic> prefsNutricao = {};

  /// Preferências do cardápio da semana (grátis, por regras): orçamento, itens fora e preços.
  PrefsCardapio prefsCardapio = PrefsCardapio();

  /// Quantos planos e ajustes ainda restam no mês, segundo o servidor (nulo = ainda não perguntou).
  Map<String, int>? restantesNutricao;

  /// Login obrigatório: com o login ativado nesta versão, ninguém passa da tela de entrada sem a conta Google.
  bool get precisaLogin => nuvem != null && loginDisponivel && !nuvem!.conectado;

  /// Quem tem o código de acesso do servidor (o dono do app, para testes) usa tudo.
  bool get acessoDono => codigoCoach != null;

  /// Assinatura premium ativa (ou código de acesso).
  bool get premium => acessoDono || _direitos.contains(produtoPremium);

  /// Premium por compra (não pelo código de acesso).
  bool get premiumComprado => _direitos.contains(produtoPremium);

  /// O premium inclui as compras únicas.
  bool liberado(String produto) => premium || _direitos.contains(produto);

  /// Como se identificar no servidor para usar a IA ([recurso]: coach, foto ou nutricao).
  /// Nulo = esta pessoa não tem direito (mostra a tela do Premium).
  String? credencial(String recurso) {
    if (codigoCoach != null) return 'Bearer $codigoCoach';
    if (_pelaConta) {
      final ps = nuvem!.produtosConta, sessao = nuvem!.sessao;
      final ok = ps.contains(produtoPremium) || (recurso == 'nutricao' && ps.contains(produtoMonteSuaNutricao));
      return ok && sessao != null ? 'Conta $sessao' : null;
    }
    final premiumToken = tokens[produtoPremium] ?? '';
    if (compras.contains(produtoPremium) && premiumToken.isNotEmpty) return 'Play $produtoPremium $premiumToken';
    final nutri = tokens[produtoMonteSuaNutricao] ?? '';
    if (recurso == 'nutricao' && compras.contains(produtoMonteSuaNutricao) && nutri.isNotEmpty) return 'Play $produtoMonteSuaNutricao $nutri';
    return null;
  }

  Future<void> carregar() async {
    dias = await repo.carregarDias();
    chat = await repo.carregarChat();
    codigoCoach = cofre.ler('codigo_coach');
    nome = await repo.lerConfig('nome');
    tema = await repo.lerConfig('tema') ?? 'sistema';
    idioma = await repo.lerConfig('idioma') ?? 'auto';
    apresentado = await repo.lerConfig('apresentado') == '1';
    try {
      passos = ((jsonDecode(await repo.lerConfig('passos') ?? '[]') as List).cast<String>()).toSet();
    } catch (_) {}
    final pj = await repo.lerConfig('perfil');
    if (pj != null) {
      try {
        perfil = Perfil.fromJson(Map<String, dynamic>.from(jsonDecode(pj)));
      } catch (_) {}
    }
    perfilAtual = perfil;
    modoRefeicao = await repo.lerConfig('modo_refeicao') ?? 'lista';
    lembretes = Lembretes.ler(await repo.lerConfig('lembretes'));
    try {
      videos = Map<String, String>.from(jsonDecode(await repo.lerConfig('videos') ?? '{}'));
    } catch (_) {}
    try {
      compras = ((jsonDecode(await repo.lerConfig('compras') ?? '[]') as List).cast<String>()).toSet();
    } catch (_) {}
    try {
      tokens = Map<String, String>.from(jsonDecode(cofre.ler('compras_tokens') ?? '{}'));
    } catch (_) {}
    try {
      final pn = await repo.lerConfig('nutricao_plano');
      if (pn != null) {
        final j = Map<String, dynamic>.from(jsonDecode(pn));
        planoNutricao = j['plano'] is Map ? Map<String, dynamic>.from(j['plano']) : null;
        planoNutricaoEm = j['em'] as String?;
      }
      prefsNutricao = Map<String, dynamic>.from(jsonDecode(await repo.lerConfig('nutricao_prefs') ?? '{}'));
    } catch (_) {}
    try {
      final pc = await repo.lerConfig('cardapio');
      if (pc != null) prefsCardapio = PrefsCardapio.fromJson(jsonDecode(pc) as Map);
    } catch (_) {}
    _lerTreinos(await repo.lerConfig('treinos'), await repo.lerConfig('semana'));
    notifyListeners();
  }

  /// A nuvem trouxe dados (outro celular ou primeiro login): relê tudo e refaz os lembretes.
  Future<void> recarregarDaNuvem() async {
    await carregar();
    await reagendarLembretes();
  }

  void _lerTreinos(String? tj, String? sj) {
    try {
      final l = (jsonDecode(tj ?? '[]') as List).map((x) => TreinoPersonalizado.fromJson(Map<String, dynamic>.from(x)));
      treinos = {for (final t in l) t.id: t};
    } catch (_) {}
    try {
      final m = sj == null ? null : Map<String, dynamic>.from(jsonDecode(sj));
      semana = m?.map((k, v) => MapEntry(int.parse(k), '$v'));
    } catch (_) {}
    treinosPersonalizados = treinos;
    semanaPersonalizada = semana;
  }

  String get _treinosJson => jsonEncode(treinos.values.map((t) => t.toJson()).toList());
  String? get _semanaJson => semana == null ? null : jsonEncode(semana!.map((k, v) => MapEntry('$k', v)));

  /// Marca o produto como comprado (depois do pagamento ou da restauração) e liga a compra
  /// à conta Google logada. Devolve uma mensagem se não deu para ligar, ou null.
  Future<String?> registrarCompra(Compra c) async {
    compras = {...compras, c.produto};
    if (c.token.isNotEmpty) tokens = {...tokens, c.produto: c.token};
    _salvarCompras();
    return nuvem?.vincular(c.produto, c.token);
  }

  /// Liga à conta logada as compras da Play deste celular que ela ainda não tem (ao abrir o app).
  Future<void> vincularCompras() async {
    final n = nuvem;
    if (n == null || !n.conectado) return;
    for (final e in tokens.entries) {
      if (e.value.isNotEmpty && !n.produtosConta.contains(e.key)) await n.vincular(e.key, e.value);
    }
  }

  /// Acerta as compras com o que a Google Play diz que está ativo agora (ao abrir o app).
  /// Assinatura vencida ou compra reembolsada sai; liberações do modo de teste (sem token) ficam.
  void sincronizarCompras(List<Compra> ativas) {
    final porProduto = {for (final c in ativas) c.produto: c.token};
    final antes = '$compras$tokens';
    compras = {
      for (final p in compras)
        if (porProduto.containsKey(p) || (tokens[p] ?? '').isEmpty) p,
      ...porProduto.keys,
    };
    tokens = {
      for (final e in tokens.entries)
        if (porProduto.containsKey(e.key)) e.key: e.value,
      ...porProduto,
    };
    if (antes != '$compras$tokens') _salvarCompras();
    vincularCompras();
  }

  void _salvarCompras() {
    notifyListeners();
    repo.salvarConfig('compras', jsonEncode(compras.toList()));
    cofre.gravar('compras_tokens', jsonEncode(tokens));
  }

  /// Guarda o plano alimentar que o servidor gerou.
  void setPlanoNutricao(Map<String, dynamic> plano) {
    planoNutricao = plano;
    planoNutricaoEm = hoje();
    notifyListeners();
    repo.salvarConfig('nutricao_plano', jsonEncode({'plano': plano, 'em': planoNutricaoEm}));
  }

  void setPrefsNutricao(Map<String, dynamic> p) {
    prefsNutricao = p;
    repo.salvarConfig('nutricao_prefs', jsonEncode(p));
  }

  void setPrefsCardapio(PrefsCardapio p) {
    prefsCardapio = p;
    notifyListeners();
    repo.salvarConfig('cardapio', jsonEncode(p.toJson()));
  }

  void setRestantesNutricao(Map<String, int>? r) {
    restantesNutricao = r;
    notifyListeners();
  }

  /// Cria ou atualiza um treino montado.
  void salvarTreino(TreinoPersonalizado t) {
    treinos = {...treinos, t.id: t.copia()};
    treinosPersonalizados = treinos;
    notifyListeners();
    repo.salvarConfig('treinos', _treinosJson);
  }

  /// Apaga um treino montado. Os dias da semana que usavam esse treino viram descanso.
  /// O histórico (séries e cargas) continua salvo.
  void apagarTreino(String id) {
    treinos = {...treinos}..remove(id);
    treinosPersonalizados = treinos;
    repo.salvarConfig('treinos', _treinosJson);
    if (semana != null && semana!.values.contains('p:$id')) {
      setSemana(semana!.map((k, v) => MapEntry(k, v == 'p:$id' ? 'descanso' : v)));
    } else {
      notifyListeners();
    }
  }

  String novoIdTreino() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

  /// Salva a semana configurada (ou volta para a do plano com null) e reagenda os lembretes.
  void setSemana(Map<int, String>? s) {
    semana = s == null ? null : Map.of(s);
    semanaPersonalizada = semana;
    notifyListeners();
    repo.salvarConfig('semana', _semanaJson);
    reagendarLembretes();
  }

  String get primeiroNome => (nome ?? '').trim().split(' ').first;

  void setNome(String n) {
    nome = n.trim().isEmpty ? null : n.trim();
    notifyListeners();
    repo.salvarConfig('nome', nome);
  }

  void setTema(String t) {
    tema = t;
    notifyListeners();
    repo.salvarConfig('tema', t);
  }

  /// Troca o idioma na hora (Perfil > Idioma). 'auto' segue o idioma do celular.
  void setIdioma(String i) {
    idioma = i;
    idiomaAtual = resolverIdioma(i);
    Alimentos.retraduzir();
    notifyListeners();
    repo.salvarConfig('idioma', i);
    // Notificações já agendadas ficam no idioma novo.
    reagendarLembretes();
  }

  void concluirApresentacao() {
    apresentado = true;
    notifyListeners();
    repo.salvarConfig('apresentado', '1');
  }

  void marcarPasso(String p) {
    if (!passos.add(p)) return;
    notifyListeners();
    repo.salvarConfig('passos', jsonEncode(passos.toList()));
  }

  void setPerfil(Perfil p) {
    perfil = p;
    perfilAtual = p;
    notifyListeners();
    repo.salvarConfig('perfil', jsonEncode(p.toJson()));
    reagendarLembretes();
  }

  void setLembretes(Lembretes l) {
    lembretes = l;
    notifyListeners();
    repo.salvarConfig('lembretes', jsonEncode(l.toJson()));
    reagendarLembretes();
  }

  /// Na primeira vez que o app abre depois da avaliação, pede a permissão de notificação.
  Future<void> prepararNotificacoes() async {
    if (await repo.lerConfig('notif_pedida') == null) {
      await Notificacoes.pedirPermissao();
      await repo.salvarConfig('notif_pedida', '1');
    }
    await reagendarLembretes();
  }

  /// Reagenda as notificações conforme a semana do plano e as datas das fotos
  /// (as próximas 6, cerca de 6 meses; o app reagenda toda vez que abre).
  Future<void> reagendarLembretes() =>
      Notificacoes.agendar(lembretes, semanaPadrao, fotoDatas(addDays(hoje(), 28 * 6)).where((x) => x.compareTo(hoje()) >= 0).toList());

  Dia dia(String k) => dias[k] ?? Dia(k);

  /// Altera um dia e salva.
  void alterar(String k, void Function(Dia d) fn) {
    final d = dias[k]?.copia() ?? Dia(k);
    fn(d);
    d.atualizado = DateTime.now().toIso8601String();
    dias = {...dias, k: d};
    notifyListeners();
    repo.salvarDia(d);
  }

  void setChat(List<ChatMsg> msgs) {
    chat = msgs.length > 40 ? msgs.sublist(msgs.length - 40) : msgs;
    notifyListeners();
    repo.salvarChat(chat);
  }

  void setCodigoCoach(String? c) {
    codigoCoach = (c == null || c.isEmpty) ? null : c;
    notifyListeners();
    cofre.gravar('codigo_coach', codigoCoach);
  }

  void setModoRefeicao(String m) {
    modoRefeicao = m;
    notifyListeners();
    repo.salvarConfig('modo_refeicao', m);
  }

  void setVideo(String variante, String? id) {
    id == null ? videos.remove(variante) : videos[variante] = id;
    repo.salvarConfig('videos', jsonEncode(videos));
    notifyListeners();
  }

  String exportar() => const JsonEncoder.withIndent(' ').convert({
    'app': 'realfy',
    'versao': 1,
    'exportado': DateTime.now().toIso8601String(),
    'days': dias.map((k, v) => MapEntry(k, v.toJson())),
    if (treinos.isNotEmpty) 'treinos': treinos.values.map((t) => t.toJson()).toList(),
    if (semana != null) 'semana': semana!.map((k, v) => MapEntry('$k', v)),
  });

  /// Aceita o backup do Realfy ou o export do protótipo (mapa de dias). Retorna quantos dias entraram.
  int importar(String texto) {
    final j = jsonDecode(texto);
    final Map src = (j is Map && j['days'] is Map) ? j['days'] : j as Map;
    final novos = <String, Dia>{};
    src.forEach((k, v) {
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch('$k') && v is Map) {
        novos['$k'] = Dia.fromJson('$k', Map<String, dynamic>.from(v));
      }
    });
    dias = {...dias, ...novos};
    if (j['app'] == 'realfy' && (j['treinos'] is List || j['semana'] is Map)) {
      // Os treinos do backup se somam aos do celular (mesmo id: vale o do backup),
      // assim a semana atual nunca aponta para um treino que sumiu.
      final locais = treinos;
      _lerTreinos(j['treinos'] is List ? jsonEncode(j['treinos']) : '[]', j['semana'] is Map ? jsonEncode(j['semana']) : _semanaJson);
      treinos = {...locais, ...treinos};
      semana = semana?.map((k, v) => MapEntry(k, v.startsWith('p:') && !treinos.containsKey(v.substring(2)) ? 'descanso' : v));
      treinosPersonalizados = treinos;
      semanaPersonalizada = semana;
      repo.salvarConfig('treinos', _treinosJson);
      repo.salvarConfig('semana', _semanaJson);
      reagendarLembretes();
    }
    notifyListeners();
    repo.salvarDias(novos.values);
    return novos.length;
  }
}
