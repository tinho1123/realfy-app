import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data/alimentos.dart';
import 'data/plano.dart';
import 'data/repositorio.dart';
import 'screens/abertura.dart';
import 'screens/coach.dart';
import 'screens/corpo.dart';
import 'screens/inicio.dart';
import 'screens/nutricao.dart';
import 'screens/treino.dart';
import 'screens/triagem.dart';
import 'servicos/compras.dart';
import 'servicos/notificacoes.dart';
import 'state/diario.dart';
import 'util/datas.dart';
import 'widgets/desenhos.dart';
import 'widgets/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([Plano.carregar(), Poses.carregar(), Alimentos.carregar(), Notificacoes.iniciar()]);
  // Cobrança: modo de teste até a Play Console existir (ligar com --dart-define=COBRANCA_REAL=true).
  final loja = cobrancaRealLigada ? (LojaPlay()..iniciar()) : LojaTeste();
  // Troque RepositorioLocal por um repositório na nuvem quando houver login.
  final diario = Diario(RepositorioLocal(), loja: loja);
  await diario.carregar();
  if (loja is LojaPlay) {
    // Pagamento pendente aprovado depois (ex.: boleto) chega por aqui.
    loja.aoComprar = diario.registrarCompra;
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
    listenable: diario,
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
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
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
        : !s.apresentado
        ? Apresentacao(key: const ValueKey('apresentacao'), s: s)
        : s.perfil == null
        ? Triagem(key: const ValueKey('triagem'), s: s)
        : Inicio(key: const ValueKey('inicio'), diario: s);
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
      3 => TelaCorpo(s: s, k: k),
      _ => TelaCoach(s: s, k: k),
    };
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: KeyedSubtree(key: ValueKey('$_aba$k'), child: tela),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: _ir,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Início'),
          NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center_rounded), label: 'Treino'),
          NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant_rounded), label: 'Nutrição'),
          NavigationDestination(icon: Icon(Icons.monitor_weight_outlined), selectedIcon: Icon(Icons.monitor_weight_rounded), label: 'Corpo'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded), label: 'Coach'),
        ],
      ),
    );
  }
}
