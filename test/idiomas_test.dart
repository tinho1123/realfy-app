import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/l10n/tr.dart';
import 'package:realfy/screens/perfil.dart';
import 'package:realfy/screens/triagem.dart';
import 'package:realfy/screens/inicio.dart';
import 'package:realfy/screens/nutricao.dart';
import 'package:realfy/screens/progresso.dart';
import 'package:realfy/screens/treino.dart';
import 'package:realfy/state/diario.dart';
import 'package:realfy/widgets/tema.dart';

class _RepoMemoria implements Repositorio {
  final cfg = <String, String>{};
  @override
  Future<Map<String, Dia>> carregarDias() async => {};
  @override
  Future<void> salvarDia(Dia dia) async {}
  @override
  Future<void> salvarDias(Iterable<Dia> dias) async {}
  @override
  Future<List<ChatMsg>> carregarChat() async => [];
  @override
  Future<void> salvarChat(List<ChatMsg> msgs) async {}
  @override
  Future<String?> lerConfig(String chave) async => cfg[chave];
  @override
  Future<void> salvarConfig(String chave, String? valor) async => valor == null ? cfg.remove(chave) : cfg[chave] = valor;
}

Future<Diario> _diario() async {
  final s = Diario(_RepoMemoria());
  await s.carregar();
  s.setNome('Wellington');
  return s;
}

Widget _app(Diario s, Widget Function() tela) => MaterialApp(
  theme: temaRealfy(Cores.claro, Brightness.light),
  home: Scaffold(
    body: ListenableBuilder(listenable: s, builder: (_, _) => tela()),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Plano.carregar);
  tearDown(() => idiomaAtual = 'pt');

  const quarta = '2026-12-09';

  for (final idioma in ['en', 'es']) {
    testWidgets('telas principais abrem em $idioma sem erro nem texto estourando', (t) async {
      await t.binding.setSurfaceSize(const Size(400, 1600));
      final s = await _diario();
      s.setIdioma(idioma);
      expect(idiomaAtual, idioma);
      for (final Widget Function() tela in [
        () => TelaInicio(s: s, k: quarta, irPara: (_) {}),
        () => TelaTreino(s: s, k: quarta),
        () => TelaNutricao(s: s, k: quarta),
        () => TelaProgresso(s: s, k: quarta),
        () => TelaPerfil(s: s),
        () => Triagem(s: s),
      ]) {
        await t.pumpWidget(_app(s, tela));
        await t.pump(const Duration(milliseconds: 500));
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(_app(s, () => TelaPerfil(s: s)));
      expect(find.text(idioma == 'en' ? 'Assessment and plan' : 'Evaluación y plan'), findsOneWidget);
    });
  }

  testWidgets('Perfil > Idioma troca na hora e fica salvo', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 3000));
    final s = await _diario();
    await t.pumpWidget(_app(s, () => TelaPerfil(s: s)));
    expect(find.text('Idioma'), findsOneWidget);
    await t.tap(find.text('Español'));
    await t.pump();
    expect(idiomaAtual, 'es');
    expect(find.text('Idioma'), findsOneWidget);
    expect(find.text('Apariencia'), findsOneWidget);
    expect(await (s.repo as _RepoMemoria).lerConfig('idioma'), 'es');
    await t.tap(find.text('English'));
    await t.pump();
    expect(find.text('Language'), findsOneWidget);
    await t.tap(find.text('Português (Brasil)'));
    await t.pump();
    expect(find.text('Aparência'), findsOneWidget);
  });
}
