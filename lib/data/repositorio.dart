import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/dia.dart';

/// Onde os dados ficam guardados. Hoje: no próprio celular.
/// Quando entrar o login, basta criar outra implementação (ex.: banco de dados na nuvem)
/// e trocar em main.dart, sem mexer nas telas.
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
