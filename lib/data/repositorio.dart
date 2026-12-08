import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dia.dart';

/// Onde os dados ficam guardados: no próprio celular ([RepositorioLocal]) e, com login,
/// também na nuvem ([RepositorioSincronizado] + Sincronizador em servicos/nuvem.dart).
abstract class Repositorio {
  Future<Map<String, Dia>> carregarDias();
  Future<void> salvarDia(Dia dia);
  Future<void> salvarDias(Iterable<Dia> dias);
  Future<List<ChatMsg>> carregarChat();
  Future<void> salvarChat(List<ChatMsg> msgs);
  Future<String?> lerConfig(String chave);
  Future<void> salvarConfig(String chave, String? valor);
}

/// Implementação local com SharedPreferences: um registro JSON por dia.
class RepositorioLocal implements Repositorio {
  static const _prefixo = 'dia:';
  SharedPreferences? _sp;
  Future<SharedPreferences> get _prefs async => _sp ??= await SharedPreferences.getInstance();

  @override
  Future<Map<String, Dia>> carregarDias() async {
    final sp = await _prefs;
    final out = <String, Dia>{};
    for (final k in sp.getKeys().where((k) => k.startsWith(_prefixo))) {
      try {
        final data = k.substring(_prefixo.length);
        out[data] = Dia.fromJson(data, jsonDecode(sp.getString(k)!));
      } catch (_) {
        /* registro corrompido: ignora */
      }
    }
    return out;
  }

  @override
  Future<void> salvarDia(Dia dia) async => (await _prefs).setString('$_prefixo${dia.date}', jsonEncode(dia.toJson()));

  @override
  Future<void> salvarDias(Iterable<Dia> dias) async {
    for (final d in dias) {
      await salvarDia(d);
    }
  }

  @override
  Future<List<ChatMsg>> carregarChat() async {
    final s = (await _prefs).getString('chat');
    if (s == null) return [];
    return (jsonDecode(s) as List).map((m) => ChatMsg.fromJson(m)).toList();
  }

  @override
  Future<void> salvarChat(List<ChatMsg> msgs) async => (await _prefs).setString('chat', jsonEncode(msgs.map((m) => m.toJson()).toList()));

  @override
  Future<String?> lerConfig(String chave) async => (await _prefs).getString('cfg:$chave');

  @override
  Future<void> salvarConfig(String chave, String? valor) async {
    final sp = await _prefs;
    valor == null ? await sp.remove('cfg:$chave') : await sp.setString('cfg:$chave', valor);
  }
}

/// Grava no celular (como o [RepositorioLocal]) e anota cada mudança para o backup na nuvem.
/// Sem login, as anotações só esperam: sobem quando a pessoa entrar com a conta Google.
class RepositorioSincronizado implements Repositorio {
  final RepositorioLocal local;
  final Future<void> Function(String chave) marcar;
  RepositorioSincronizado(this.local, this.marcar);

  @override
  Future<Map<String, Dia>> carregarDias() => local.carregarDias();

  @override
  Future<void> salvarDia(Dia dia) async {
    await local.salvarDia(dia);
    await marcar('${RepositorioLocal._prefixo}${dia.date}');
  }

  @override
  Future<void> salvarDias(Iterable<Dia> dias) async {
    for (final d in dias) {
      await salvarDia(d);
    }
  }

  @override
  Future<List<ChatMsg>> carregarChat() => local.carregarChat();

  @override
  Future<void> salvarChat(List<ChatMsg> msgs) async {
    await local.salvarChat(msgs);
    await marcar('chat');
  }

  @override
  Future<String?> lerConfig(String chave) => local.lerConfig(chave);

  @override
  Future<void> salvarConfig(String chave, String? valor) async {
    await local.salvarConfig(chave, valor);
    await marcar('cfg:$chave');
  }
}
