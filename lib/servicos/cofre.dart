import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cofre: guarda os poucos segredos do app num arquivo próprio, fora do backup do Android.
///
/// O que vai aqui: o código de acesso do dono, a sessão da conta na nuvem e os tokens das
/// compras da Google Play. O resto (registros, perfil, plano) continua no SharedPreferences e
/// no backup normal. O arquivo `segredos.json` fica na pasta privada do app e está excluído do
/// backup em `android/app/src/main/res/xml/backup_*.xml`. Num celular restaurado do backup,
/// a pessoa só precisa entrar de novo (conta Google, código ou "Restaurar compras").
class Cofre {
  final File? _arquivo;
  final Map<String, String> _dados;
  Cofre._(this._arquivo, this._dados);

  /// Cofre só na memória (testes).
  factory Cofre.memoria([Map<String, String>? dados]) => Cofre._(null, {...?dados});

  static const nomeArquivo = 'segredos.json';

  /// Chaves antigas (SharedPreferences) que mudam para o cofre na primeira abertura.
  static const migrar = {'cfg:codigo_coach': 'codigo_coach', 'cfg:compras_tokens': 'compras_tokens', 'nuvem:sessao': 'nuvem:sessao'};

  /// Abre o cofre do app e traz para cá os segredos que estavam no SharedPreferences.
  static Future<Cofre> abrir(SharedPreferences sp, {Directory? pasta}) async {
    final dir = pasta ?? await getApplicationDocumentsDirectory();
    final arq = File('${dir.path}/$nomeArquivo');
    final dados = <String, String>{};
    try {
      if (await arq.exists()) dados.addAll(Map<String, String>.from(jsonDecode(await arq.readAsString()) as Map));
    } catch (_) {
      /* arquivo corrompido: começa vazio (a pessoa entra de novo) */
    }
    final cofre = Cofre._(arq, dados);
    await cofre.migrarDe(sp);
    return cofre;
  }

  /// Move os segredos antigos do SharedPreferences para o cofre e apaga de lá.
  Future<void> migrarDe(SharedPreferences sp) async {
    var mudou = false;
    for (final e in migrar.entries) {
      final v = sp.getString(e.key);
      if (v == null) continue;
      _dados.putIfAbsent(e.value, () => v);
      mudou = true;
    }
    if (!mudou) return;
    await _salvar();
    for (final k in migrar.keys) {
      await sp.remove(k);
    }
  }

  String? ler(String chave) => _dados[chave];

  Future<void> gravar(String chave, String? valor) async {
    valor == null ? _dados.remove(chave) : _dados[chave] = valor;
    await _salvar();
  }

  Future<void> _salvar() async {
    final arq = _arquivo;
    if (arq == null) return;
    // Grava num temporário e troca, para não deixar o arquivo pela metade.
    final tmp = File('${arq.path}.tmp');
    await tmp.writeAsString(jsonEncode(_dados), flush: true);
    await tmp.rename(arq.path);
  }
}
