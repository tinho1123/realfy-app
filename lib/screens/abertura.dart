import 'package:material_ui/material_ui.dart';

import '../servicos/nuvem.dart';
import '../state/diario.dart';
import 'conta.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';

/// Logo do Realfy: "R" branco num quadrado verde, com um traço de progresso.
class Logo extends StatelessWidget {
  final double tam;
  const Logo({super.key, this.tam = 88});
  @override
  Widget build(BuildContext context) => Container(
    width: tam,
    height: tam,
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFF1DB954), Color(0xFF0B7A3B)], begin: Alignment.topLeft, end: Alignment.bottomRight),
      borderRadius: BorderRadius.circular(tam * .28),
      boxShadow: [BoxShadow(color: const Color(0xFF0B7A3B).withValues(alpha: .35), blurRadius: tam * .3, offset: Offset(0, tam * .08))],
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Text(
          'R',
          style: TextStyle(color: Colors.white, fontSize: tam * .58, fontWeight: FontWeight.w900, height: 1),
        ),
        Positioned(
          bottom: tam * .14,
          child: Container(
            width: tam * .46,
            height: tam * .06,
            decoration: BoxDecoration(color: const Color(0xFFB9F5CF), borderRadius: BorderRadius.circular(99)),
          ),
        ),
      ],
    ),
  );
}

/// Tela de abertura animada (mostrada ao abrir o app).
class Splash extends StatefulWidget {
  final VoidCallback fim;
  const Splash({super.key, required this.fim});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) widget.fim();
    });
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final esc = CurvedAnimation(parent: _a, curve: Curves.easeOutBack);
    final fade = CurvedAnimation(
      parent: _a,
      curve: const Interval(.35, 1, curve: Curves.easeOut),
    );
    return Scaffold(
      backgroundColor: c.surface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(scale: esc, child: const Logo(tam: 104)),
            const SizedBox(height: 22),
            FadeTransition(
              opacity: fade,
              child: Column(
                children: [
                  Text(
                    'Realfy',
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: -1, color: c.ink),
                  ),
                  const SizedBox(height: 4),
                  Text('Treino, comida e sono no mesmo lugar', style: TextStyle(fontSize: 14, color: c.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide {
  final IconData icone;
  final String titulo, texto;
  final String? pose;
  const _Slide(this.icone, this.titulo, this.texto, {this.pose});
}

const _slides = [
  _Slide(
    Icons.fitness_center_rounded,
    'Treine com um plano de verdade',
    'Escolha o treino do dia e siga o passo a passo, um exercício por vez, com desenho, carga sugerida e cronômetro de descanso.',
    pose: 'benchA',
  ),
  _Slide(
    Icons.restaurant_rounded,
    'Coma para crescer',
    'Registre suas refeições e acompanhe a proteína do dia. Atalhos prontos para ovo, frango, leite e muito mais.',
  ),
  _Slide(Icons.insights_rounded, 'Veja sua evolução', 'Peso, sono, cargas e fotos ficam guardados. Toda semana um check-in mostra como você foi.'),
];

/// Apresentação inicial: 3 telas + pedido do nome.
class Apresentacao extends StatefulWidget {
  final Diario s;
  final VoidCallback? aoConcluir;
  const Apresentacao({super.key, required this.s, this.aoConcluir});
  @override
  State<Apresentacao> createState() => _ApresentacaoState();
}

class _ApresentacaoState extends State<Apresentacao> {
  final _pg = PageController();
  late final _nome = TextEditingController(text: widget.s.nome ?? '');
  int _i = 0;
  int get _total => _slides.length + 1;

  void _avancar() {
    FocusScope.of(context).unfocus();
    if (_i < _total - 1) {
      _pg.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    } else if (_nome.text.trim().isNotEmpty) {
      widget.s.setNome(_nome.text);
      widget.s.concluirApresentacao();
      widget.aoConcluir?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final ultimo = _i == _total - 1;
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
              child: Row(
                children: [
                  const Logo(tam: 32),
                  const SizedBox(width: 10),
                  Text(
                    'Realfy',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: c.ink),
                  ),
                  const Spacer(),
                  if (!ultimo) TextButton(onPressed: () => _pg.jumpToPage(_total - 1), child: const Text('Pular')),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pg,
                onPageChanged: (i) => setState(() => _i = i),
                children: [for (final s in _slides) _pagina(c, s), _paginaNome(c)],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var k = 0; k < _total; k++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: k == _i ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(color: k == _i ? c.accent : c.line, borderRadius: BorderRadius.circular(99)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ListenableBuilder(
                      listenable: _nome,
                      builder: (_, _) =>
                          FilledButton(onPressed: ultimo && _nome.text.trim().isEmpty ? null : _avancar, child: Text(ultimo ? 'Começar' : 'Continuar')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pagina(Cores c, _Slide s) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          height: 230,
          decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(28)),
          child: s.pose != null
              ? Padding(padding: const EdgeInsets.all(18), child: PoseSimples(s.pose!))
              : Center(child: IconeQuadro(s.icone, tam: 96, fundo: c.surface)),
        ),
        const SizedBox(height: 32),
        Titulo(s.titulo, size: 28),
        const SizedBox(height: 12),
        Text(s.texto, style: TextStyle(fontSize: 16, height: 1.5, color: c.muted)),
      ],
    ),
  );

  Widget _paginaNome(Cores c) => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 30),
        IconeQuadro(Icons.waving_hand_rounded, tam: 64, fundo: c.accentSoft),
        const SizedBox(height: 28),
        const Titulo('Como podemos te chamar?', size: 28),
        const SizedBox(height: 10),
        Text('Seu nome aparece nas saudações e no seu perfil.', style: TextStyle(fontSize: 16, height: 1.5, color: c.muted)),
        const SizedBox(height: 26),
        TextField(
          controller: _nome,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          decoration: const InputDecoration(hintText: 'Seu nome', prefixIcon: Icon(Icons.person_outline)),
          onSubmitted: (_) => _avancar(),
        ),
        if (loginDisponivel && widget.s.nuvem?.conectado == false) ...[
          const SizedBox(height: 22),
          Center(
            child: TextButton.icon(
              onPressed: _entrando ? null : _entrar,
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text(_entrando ? 'Entrando…' : 'Já uso o Realfy: entrar com Google'),
            ),
          ),
        ],
      ],
    ),
  );

  bool _entrando = false;

  /// Celular novo: entra com a conta e traz os dados. Se a apresentação já tinha sido feita, o app segue direto.
  Future<void> _entrar() async {
    setState(() => _entrando = true);
    final msg = await entrarComGoogle(widget.s);
    if (!mounted) return;
    setState(() => _entrando = false);
    if ((widget.s.nome ?? '').isNotEmpty) _nome.text = widget.s.nome!;
    if (msg != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
