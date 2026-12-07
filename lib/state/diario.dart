import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/repositorio.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../models/perfil.dart';
import '../servicos/notificacoes.dart';
import '../util/datas.dart';

/// Estado do app: todos os dias registrados + chat. As telas escutam este objeto.
class Diario extends ChangeNotifier {
  final Repositorio repo;
  Diario(this.repo);

  Map<String, Dia> dias = {};
  List<ChatMsg> chat = [];
  String? codigoCoach;

  /// Perfil e preferências (salvos no celular).
  String? nome;
  String tema = 'sistema'; // sistema, claro, escuro
  bool apresentado = false;

  /// Avaliação inicial (triagem). Nula até a pessoa responder.
  Perfil? perfil;

  /// Preferências de lembretes no celular.
  Lembretes lembretes = Lembretes();

  /// Vídeos do YouTube escolhidos pela pessoa: id da variante → id do vídeo.
  Map<String, String> videos = {};

  /// Último jeito escolhido para registrar refeição por foto: lista (sem IA) ou ia.
  String modoRefeicao = 'lista';

  Future<void> carregar() async {
    dias = await repo.carregarDias();
    chat = await repo.carregarChat();
    codigoCoach = await repo.lerConfig('codigo_coach');
    nome = await repo.lerConfig('nome');
    tema = await repo.lerConfig('tema') ?? 'sistema';
    apresentado = await repo.lerConfig('apresentado') == '1';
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
    notifyListeners();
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

  void concluirApresentacao() {
    apresentado = true;
    notifyListeners();
    repo.salvarConfig('apresentado', '1');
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
    repo.salvarConfig('codigo_coach', codigoCoach);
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

  String exportar() => const JsonEncoder.withIndent(' ')
      .convert({'app': 'realfy', 'versao': 1, 'exportado': DateTime.now().toIso8601String(), 'days': dias.map((k, v) => MapEntry(k, v.toJson()))});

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
    notifyListeners();
    repo.salvarDias(novos.values);
    return novos.length;
  }
}
