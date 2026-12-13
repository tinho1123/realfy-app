import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/alimentos.dart';
import 'data/plano.dart';
import 'data/repositorio.dart';
import 'screens/abertura.dart';
import 'screens/coach.dart';
import 'screens/conta.dart';
import 'screens/inicio.dart';
import 'screens/nutricao.dart';
import 'screens/progresso.dart';
import 'screens/treino.dart';
import 'screens/triagem.dart';
import 'servicos/cofre.dart';
import 'servicos/compras.dart';
import 'servicos/notificacoes.dart';
import 'servicos/nuvem.dart';
import 'state/diario.dart';
import 'util/datas.dart';
import 'widgets/desenhos.dart';
import 'widgets/tema.dart';
import 'l10n/tr.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([Plano.carregar(), Poses.carregar(), Alimentos.carregar(), Notificacoes.iniciar()]);
  // Cobrança: modo de teste até a Play Console existir (ligar com --dart-define=COBRANCA_REAL=true).
  final loja = cobrancaRealLigada ? (LojaPlay()..iniciar()) : LojaTeste();
  // Dados no celular + backup na nuvem quando a pessoa entra com a conta Google.
  final sp = await SharedPreferences.getInstance();
  // Segredos (sessão, código do dono, tokens de compra) num arquivo fora do backup do Android.
  final cofre = await Cofre.abrir(sp);
  final nuvem = Sincronizador(sp, cofre: cofre);
  final diario = Diario(RepositorioSincronizado(RepositorioLocal(), nuvem.marcar), loja: loja, nuvem: nuvem, cofre: cofre);
  await diario.carregar();
  // Idioma: o escolhido em Perfil > Idioma ou o do celular (sem pedir localização).
  idiomaAtual = resolverIdioma(diario.idioma);
  if (idiomaAtual != 'pt') Alimentos.retraduzir();
  nuvem.aoReceber = diario.recarregarDaNuvem;
  WidgetsBinding.instance.addObserver(nuvem);
  unawaited(nuvem.sincronizar());
  if (loja is LojaPlay) {
    // Pagamento pendente aprovado depois (ex.: boleto) chega por aqui.
    loja.aoComprar = (c) => diario.registrarCompra(c);
    // Assinatura renovada, vencida ou compra reembolsada: acerta ao abrir o app, sem travar a abertura.
    unawaited(loja.restaurar().then((ativas) => ativas == null ? null : diario.sincronizarCompras(ativas)));
  }
  runApp(RealfyApp(diario: diario));
}

class RealfyApp extends StatelessWidget {
  final Diario diario;
  const RealfyApp({super.key, required this.diario});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([diario, ?diario.nuvem]),
    builder: (context, _) => MaterialApp(
      title: 'Realfy',
      debugShowCheckedModeBanner: false,
      themeMode: switch (diario.tema) {
        'claro' => ThemeMode.light,
        'escuro' => ThemeMode.dark,
        _ => ThemeMode.system,
      },
      theme: temaRealfy(Cores.claro, Brightness.light),
      darkTheme: temaRealfy(Cores.escuro, Brightness.dark),
      // Idioma do celular (sem pedir localização) ou o escolhido em Perfil > Idioma; sem suporte, inglês.
      locale: localeDo(idiomaAtual),
      supportedLocales: [for (final i in idiomasSuportados) localeDo(i)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Raiz(diario: diario),
    ),
  );
}

/// Splash → apresentação (só na primeira vez) → app.
class Raiz extends StatefulWidget {
  final Diario diario;
  const Raiz({super.key, required this.diario});
  @override
  State<Raiz> createState() => _RaizState();
}

class _RaizState extends State<Raiz> {
  bool _splash = true;

  @override
  Widget build(BuildContext context) {
    final s = widget.diario;
    final Widget tela = _splash
        ? Splash(key: const ValueKey('splash'), fim: () => setState(() => _splash = false))
        : s.precisaLogin
        ? TelaLogin(key: const ValueKey('login'), s: s)
        : !s.apresentado
        ? Apresentacao(key: const ValueKey('apresentacao'), s: s)
        : s.perfil == null
        ? Triagem(key: const ValueKey('triagem'), s: s)
        // A chave com o idioma remonta as abas ao trocar em Perfil > Idioma, para todos os textos mudarem na hora.
        : Inicio(key: ValueKey('inicio-$idiomaAtual'), diario: s);
    return AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: tela);
  }
}

class Inicio extends StatefulWidget {
  final Diario diario;
  const Inicio({super.key, required this.diario});
  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> {
  int _aba = 0;
  String _k = hoje();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.diario.prepararNotificacoes());
    // Vira o dia sozinho se o app ficar aberto depois da meia-noite.
    _t = Timer.periodic(const Duration(minutes: 1), (_) {
      if (hoje() != _k) setState(() => _k = hoje());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _ir(int i) => setState(() => _aba = i);

  @override
  Widget build(BuildContext context) {
    final s = widget.diario, k = _k;
    final tela = switch (_aba) {
      0 => TelaInicio(s: s, k: k, irPara: _ir),
      1 => TelaTreino(s: s, k: k),
      2 => TelaNutricao(s: s, k: k),
      _ => TelaProgresso(s: s, k: k),
    };
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: KeyedSubtree(key: ValueKey('$_aba$k'), child: tela),
        ),
      ),
      // Coach em todas as abas, sem ocupar uma aba inteira.
      floatingActionButton: FloatingActionButton(
        tooltip: tr('Falar com o coach'),
        heroTag: 'coach',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => Scaffold(
              appBar: AppBar(),
              body: SafeArea(
                top: false,
                child: ListenableBuilder(
                  listenable: s,
                  builder: (_, _) => TelaCoach(s: s, k: k),
                ),
              ),
            ),
          ),
        ),
        child: const Icon(Icons.chat_bubble_rounded),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: _ir,
        destinations: [
          NavigationDestination(icon: Icon(Icons.today_outlined), selectedIcon: Icon(Icons.today_rounded), label: tr('Hoje')),
          NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center_rounded), label: tr('Treino')),
          NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant_rounded), label: tr('Comida')),
          NavigationDestination(icon: Icon(Icons.insights_outlined), selectedIcon: Icon(Icons.insights_rounded), label: tr('Progresso')),
        ],
      ),
    );
  }
}
