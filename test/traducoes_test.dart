import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_test/flutter_test.dart';
import 'package:realfy/l10n/en.dart';
import 'package:realfy/l10n/es.dart';
import 'package:realfy/l10n/tr.dart';
import 'package:realfy/util/datas.dart';

/// Lê todos os textos tr('...') do código (lib/), como o Dart os enxerga.
Set<String> textosDoCodigo() {
  final re = RegExp(r"\btr\('((?:[^'\\\n]|\\.)*)'");
  final out = <String>{};
  for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (!f.path.endsWith('.dart') || f.path.contains('l10n')) continue;
    for (final m in re.allMatches(f.readAsStringSync())) {
      out.add(m.group(1)!.replaceAllMapped(RegExp(r'\\(.)'), (x) => x.group(1) == 'n' ? '\n' : x.group(1)!));
    }
  }
  return out;
}

Set<String> marcadores(String s) => RegExp(r'\{\d+\}').allMatches(s).map((m) => m.group(0)!).toSet();

void main() {
  tearDown(() => idiomaAtual = 'pt');

  test('todo texto do app tem tradução em inglês e espanhol', () {
    final textos = textosDoCodigo();
    expect(textos.length, greaterThan(500));
    expect(textos.where((t) => !textosEn.containsKey(t)).toList(), isEmpty, reason: 'faltam em en.dart');
    expect(textos.where((t) => !textosEs.containsKey(t)).toList(), isEmpty, reason: 'faltam em es.dart');
  });

  test('inglês e espanhol têm as mesmas chaves e os mesmos {0}, {1}...', () {
    expect(textosEn.keys.toSet(), textosEs.keys.toSet());
    for (final k in textosEn.keys) {
      expect(marcadores(textosEn[k]!), marcadores(k), reason: 'en: $k');
      expect(marcadores(textosEs[k]!), marcadores(k), reason: 'es: $k');
    }
  });

  test('idioma do celular: pt e es suportados, outros caem no inglês', () {
    expect(resolverIdioma('auto', const Locale('pt', 'BR')), 'pt');
    expect(resolverIdioma('auto', const Locale('pt', 'PT')), 'pt');
    expect(resolverIdioma('auto', const Locale('es', 'MX')), 'es');
    expect(resolverIdioma('auto', const Locale('en', 'US')), 'en');
    expect(resolverIdioma('auto', const Locale('fr', 'FR')), 'en');
    expect(resolverIdioma(null, const Locale('de')), 'en');
    // Escolha do Perfil vence o idioma do celular.
    expect(resolverIdioma('es', const Locale('pt', 'BR')), 'es');
    expect(resolverIdioma('pt', const Locale('en', 'US')), 'pt');
  });

  test('tr troca o texto e os valores no idioma ativo', () {
    expect(tr('Objetivo: {0}', ['X']), 'Objetivo: X');
    idiomaAtual = 'en';
    expect(tr('Objetivo: {0}', ['X']), 'Goal: X');
    expect(tr('Texto que não existe'), 'Texto que não existe');
    idiomaAtual = 'es';
    expect(tr('Objetivo: {0}', ['X']), 'Objetivo: X');
    expect(tr('Salvar'), 'Guardar');
  });

  test('datas e decimais seguem o idioma', () {
    expect(fmtDiaLongo('2026-12-14'), 'segunda, 14 de dez');
    expect(fmtKg(82.5), '82,5');
    idiomaAtual = 'en';
    expect(fmtDiaLongo('2026-12-14'), 'Monday, Dec 14');
    expect(fmtKg(82.5), '82.5');
    idiomaAtual = 'es';
    expect(fmtData('2026-12-14'), '14 dic');
  });
}
