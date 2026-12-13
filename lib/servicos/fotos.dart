import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/tr.dart';

/// Fotos de progresso: ficam numa pasta privada do app, só neste celular.
class Fotos {
  static List<(String, String)> get poses => [('frente', tr('Frente')), ('lado', tr('Lado')), ('costas', tr('Costas'))];
  static Directory? _pasta;

  static bool get disponivel => !kIsWeb;

  static Future<Directory> pasta() async {
    if (_pasta != null) return _pasta!;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}/fotos');
    if (!d.existsSync()) d.createSync(recursive: true);
    return _pasta = d;
  }

  /// Arquivo de uma foto salva (ou null se não existir mais).
  static Future<File?> arquivo(String nome) async {
    if (!disponivel) return null;
    final f = File('${(await pasta()).path}/$nome');
    return f.existsSync() ? f : null;
  }

  /// Tira (ou escolhe) a foto e salva como `<data>_<pose>_<hora>.jpg`. Retorna o nome do arquivo.
  static Future<String?> capturar(String data, String pose, {bool galeria = false}) async {
    if (!disponivel) return null;
    final x = await ImagePicker().pickImage(source: galeria ? ImageSource.gallery : ImageSource.camera, maxWidth: 1600, imageQuality: 85);
    if (x == null) return null;
    final nome = '${data}_${pose}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(x.path).copy('${(await pasta()).path}/$nome');
    return nome;
  }

  static Future<void> apagar(String nome) async {
    final f = await arquivo(nome);
    if (f != null) await f.delete();
  }
}
