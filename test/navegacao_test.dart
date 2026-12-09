import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/logic/regras.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/screens/conta.dart';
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

  // Quarta-feira: dia de musculação no plano padrão.
  const quarta = '2026-12-09';

  testWidgets('Hoje: treino em destaque, lista do dia e primeiros passos', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 1400));
    final s = await _diario();
    await t.pumpWidget(_app(s, () => TelaInicio(s: s, k: quarta, irPara: (_) {})));
    expect(find.text('AGORA'), findsOneWidget);
    expect(find.text('Começar treino'), findsOneWidget);
    expect(find.textContaining('Seu dia'), findsOneWidget);
    expect(find.text('Seus primeiros passos'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Hoje: +1 copo soma água e Dispensar esconde os primeiros passos', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 1400));
    final s = await _diario();
    await t.pumpWidget(_app(s, () => TelaInicio(s: s, k: quarta, irPara: (_) {})));
    await t.tap(find.text('+1 copo'));
    await t.pump();
    expect(s.dia(quarta).aguaMl, 250);
    await t.tap(find.text('Dispensar'));
    await t.pump();
    expect(find.text('Seus primeiros passos'), findsNothing);
    expect(s.passos, contains('dispensado'));
  });

  testWidgets('Hoje: + Refeição abre as 3 opções e o toque rápido soma proteína', (t) async {
    await t.binding.setSurfaceSize(const Size(400, 1400));
    final s = await _diario();
    await t.pumpWidget(_app(s, () => TelaInicio(s: s, k: quarta, irPara: (_) {})));
    await t.tap(find.text('+ Refeição'));
    await t.pumpAndSettle();
    expect(find.text('Tirar foto do prato'), findsOneWidget);
    expect(find.text('Escrever'), findsOneWidget);
    await t.tap(find.text('Toque rápido'));
    await t.pumpAndSettle();
    final a = plano.atalhos.first;
    await t.tap(find.text(a.d));
    await t.pumpAndSettle();
    expect(s.dia(quarta).proteina, a.p);
  });

  testWidgets('Treino, Comida e Progresso abrem sem erro', (t) async {
    // A fonte de teste é bem mais larga que a do celular; a tela larga evita falso alarme de texto cortado.
    await t.binding.setSurfaceSize(const Size(800, 2400));
    final s = await _diario();
    for (final Widget Function() tela in [() => TelaTreino(s: s, k: quarta), () => TelaNutricao(s: s, k: quarta), () => TelaProgresso(s: s, k: quarta)]) {
      await t.pumpWidget(_app(s, tela));
      await t.pump();
    }
    await t.pumpWidget(_app(s, () => TelaTreino(s: s, k: quarta)));
    expect(find.text('Outros treinos'), findsOneWidget);
    expect(find.text('Organizar'), findsOneWidget);
    await t.pumpWidget(_app(s, () => TelaNutricao(s: s, k: quarta)));
    expect(find.text('Registrar refeição'), findsOneWidget);
    await t.pumpWidget(_app(s, () => TelaProgresso(s: s, k: quarta)));
    expect(find.text('Recordes e histórico'), findsOneWidget);
  });

  testWidgets('tela de login obrigatório mostra o botão Entrar com Google', (t) async {
    final s = await _diario();
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: TelaLogin(s: s),
      ),
    );
    expect(find.text('Bem-vindo ao Realfy'), findsOneWidget);
    expect(find.text('Entrar com Google'), findsOneWidget);
    // Sem login ativado nesta compilação de teste, ninguém fica preso na tela de entrada.
    expect(s.precisaLogin, isFalse);
  });
}
