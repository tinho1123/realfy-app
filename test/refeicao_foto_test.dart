import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:realfy/data/alimentos.dart';
import 'package:realfy/data/plano.dart';
import 'package:realfy/data/repositorio.dart';
import 'package:realfy/models/dia.dart';
import 'package:realfy/screens/refeicao_foto.dart';
import 'package:realfy/state/diario.dart';
import 'package:realfy/widgets/tema.dart';

/// Repositório em memória para os testes de tela.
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Plano.carregar();
    Alimentos.usar(jsonDecode(File('assets/taco.json').readAsStringSync()) as List);
  });

  testWidgets('marca um alimento pela lista e salva a refeição', (t) async {
    t.view.physicalSize = const Size(360, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = Diario(_RepoMemoria());
    await t.pumpWidget(
      MaterialApp(
        theme: temaRealfy(Cores.claro, Brightness.light),
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.push(
                  ctx,
                  MaterialPageRoute(
                    builder: (_) => TelaRefeicaoFoto(s: s, k: '2026-12-07'),
                  ),
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(find.text('Marcar alimentos'), findsOneWidget);
    // Sem COACH_URL nesta compilação, o modo com IA explica que está desligado.
    await t.tap(find.text('IA analisa a foto'));
    await t.pump();
    expect(find.textContaining('precisa do coach ligado'), findsOneWidget);
    await t.tap(find.text('Marcar alimentos'));
    await t.pump();

    await t.tap(find.text('Ovo cozido'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.add_rounded).last); // 1 → 1,5 → 2 unidades
    await t.tap(find.byIcon(Icons.add_rounded).last);
    await t.pump();
    expect(find.textContaining('100 g = 13,3 g de proteína'), findsOneWidget);
    await t.tap(find.text('Adicionar'));
    await t.pumpAndSettle();
    expect(find.textContaining('2 unidade · 100 g'), findsOneWidget);

    await t.tap(find.textContaining('Salvar ·'));
    await t.pumpAndSettle();
    final r = s.dia('2026-12-07').refeicoes.single;
    expect(r.prot, 13);
    expect(r.itens.single.alimentoId, 'ovo-cozido');
    expect(r.modo, 'lista');
  });
}
