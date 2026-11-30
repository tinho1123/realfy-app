import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data/plano.dart';
import 'data/repositorio.dart';
import 'logic/regras.dart';
import 'screens/coach.dart';
import 'screens/comida.dart';
import 'screens/corpo.dart';
import 'screens/historico.dart';
import 'screens/hoje.dart';
import 'state/diario.dart';
import 'util/datas.dart';
import 'widgets/desenhos.dart';
import 'widgets/tema.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([Plano.carregar(), Poses.carregar()]);
  // Troque RepositorioLocal por um repositório na nuvem quando houver login.
  final diario = Diario(RepositorioLocal());
  await diario.carregar();
  runApp(RealfyApp(diario: diario));
}

class RealfyApp extends StatelessWidget {
  final Diario diario;
  const RealfyApp({super.key, required this.diario});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Realfy',
    debugShowCheckedModeBanner: false,
    theme: temaRealfy(Cores.claro, Brightness.light),
    darkTheme: temaRealfy(Cores.escuro, Brightness.dark),
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Inicio(diario: diario),
  );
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
  final _scroll = ScrollController();
  static const _nomes = ['Hoje', 'Comida', 'Corpo', 'Histórico', 'Coach'];

  @override
  void initState() {
    super.initState();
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

  void _ir(int i) {
    setState(() => _aba = i);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return ListenableBuilder(
      listenable: widget.diario,
      builder: (context, _) {
        final s = widget.diario, k = _k;
        final tela = switch (_aba) {
          0 => TelaHoje(s: s, k: k, irPara: _ir),
          1 => TelaComida(s: s, k: k),
          2 => TelaCorpo(s: s, k: k),
          3 => TelaHistorico(s: s, k: k),
          _ => TelaCoach(s: s, k: k),
        };
        return Scaffold(
          body: SafeArea(
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${fmtDiaLongo(k)} · semana ${semanaCiclo(k).clamp(1, 999)} do ciclo'.toUpperCase(),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.1, color: c.accent),
                            ),
                            Text(_nomes[_aba], style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, height: 1.1)),
                          ],
                        ),
                      ),
                      Text(
                        'Realfy',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.accent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  KeyedSubtree(key: ValueKey('$_aba$k'), child: tela),
                ],
              ),
            ),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _aba,
            onDestinationSelected: _ir,
            destinations: const [
              NavigationDestination(icon: Icon(Icons.fitness_center), label: 'Hoje'),
              NavigationDestination(icon: Icon(Icons.restaurant), label: 'Comida'),
              NavigationDestination(icon: Icon(Icons.monitor_weight_outlined), label: 'Corpo'),
              NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Histórico'),
              NavigationDestination(icon: Icon(Icons.chat_bubble_outline), label: 'Coach'),
            ],
          ),
        );
      },
    );
  }
}
