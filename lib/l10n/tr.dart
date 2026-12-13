import 'dart:ui' show Locale, PlatformDispatcher;

import 'en.dart';
import 'es.dart';

/// Tradução do app.
///
/// O texto em português é a própria chave: `tr('Olá, {0}!', [nome])`.
/// As tabelas de inglês e espanhol ficam em `en.dart` e `es.dart`.
/// Em português o texto volta igual, então nada muda para quem usa pt-BR.
/// O idioma vem do celular (sem pedir localização) ou da escolha em Perfil > Idioma.

/// Idiomas que o app fala. O primeiro de cada par é o código salvo em Perfil > Idioma.
const idiomasSuportados = ['pt', 'en', 'es'];

/// Nome de cada idioma, escrito no próprio idioma (assim a pessoa acha o dela).
const nomesIdiomas = {'pt': 'Português (Brasil)', 'en': 'English', 'es': 'Español'};

/// Idioma ativo agora ('pt', 'en' ou 'es'). Testes e código antigo continuam em português.
String idiomaAtual = 'pt';

const _tabelas = <String, Map<String, String>>{'en': textosEn, 'es': textosEs};

/// Traduz [pt] para o idioma ativo e troca {0}, {1}... pelos [args].
/// Sem tradução na tabela, cai no inglês e depois no português.
String tr(String pt, [List<Object?> args = const []]) {
  var s = idiomaAtual == 'pt' ? pt : (_tabelas[idiomaAtual]?[pt] ?? textosEn[pt] ?? pt);
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i] ?? ''}');
  }
  return s;
}

/// Decide o idioma: a escolha do Perfil ('pt', 'en', 'es') ou, em 'auto', o idioma do celular.
/// Idioma do celular que o app não fala (ex.: francês) vira inglês.
String resolverIdioma(String? escolha, [Locale? celular]) {
  if (escolha != null && idiomasSuportados.contains(escolha)) return escolha;
  final l = celular ?? PlatformDispatcher.instance.locale;
  return idiomasSuportados.contains(l.languageCode) ? l.languageCode : 'en';
}

/// Locale do Flutter para o idioma (datas, botões do sistema, teclado).
Locale localeDo(String idioma) => switch (idioma) {
  'pt' => const Locale('pt', 'BR'),
  'es' => const Locale('es'),
  _ => const Locale('en'),
};

/// Código enviado ao servidor do coach (`pt-BR`, `en` ou `es`).
String get idiomaServidor => idiomaAtual == 'pt' ? 'pt-BR' : idiomaAtual;

/// Separador decimal do idioma: "1,5" em português e espanhol, "1.5" em inglês.
extension Decimal on String {
  String get dec => idiomaAtual == 'en' ? this : replaceAll('.', ',');
}
