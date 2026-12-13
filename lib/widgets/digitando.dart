import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tema.dart';
import '../l10n/tr.dart';

/// Depois desse tempo sem resposta, o balão de "digitando…" vira um
/// esqueleto (skeleton) da resposta, para mostrar que ela está sendo montada.
const atrasoSkeleton = Duration(seconds: 3);

/// Balão do coach enquanto ele responde.
///
/// Começa com três pontinhos pulando ("digitando…"). Se a resposta demorar
/// mais que [atraso], troca por linhas cinza que brilham, no formato de uma
/// resposta, com o texto "Montando a resposta…".
///
/// Quem ativou "Remover animações" no Android vê tudo parado.
class BalaoDigitando extends StatefulWidget {
  final Duration atraso;
  const BalaoDigitando({super.key, this.atraso = atrasoSkeleton});
  @override
  State<BalaoDigitando> createState() => _BalaoDigitandoState();
}

class _BalaoDigitandoState extends State<BalaoDigitando> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
  Timer? _timer;
  bool _skeleton = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.atraso, () {
      if (mounted) setState(() => _skeleton = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _anim
        ..stop()
        ..value = .5;
    } else if (!_anim.isAnimating) {
      _anim.repeat();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final largura = MediaQuery.sizeOf(context).width * .8;
    return Semantics(
      liveRegion: true,
      label: _skeleton ? tr('Coach montando a resposta') : tr('Coach digitando'),
      child: ExcludeSemantics(
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignment: Alignment.topLeft,
            child: Container(
              key: const ValueKey('balao-digitando'),
              constraints: BoxConstraints(maxWidth: largura),
              width: _skeleton ? largura : null,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: _skeleton ? _linhas(c) : _pontos(c),
            ),
          ),
        ),
      ),
    );
  }

  /// Três pontinhos que sobem e descem um depois do outro.
  Widget _pontos(Cores c) => AnimatedBuilder(
    animation: _anim,
    builder: (context, _) => Row(
      key: const ValueKey('pontos'),
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        for (var i = 0; i < 3; i++)
          Transform.translate(
            offset: Offset(0, -4 * _pulo(_anim.value, i)),
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: Color.lerp(c.muted, c.accent, _pulo(_anim.value, i)),
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    ),
  );

  /// Linhas de esqueleto com um brilho passando da esquerda para a direita.
  Widget _linhas(Cores c) => AnimatedBuilder(
    animation: _anim,
    builder: (context, _) {
      final brilho = Color.lerp(c.line, c.surface, .7)!;
      final x = -1.5 + 3 * _anim.value;
      Widget barra(double fator) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: fator,
        child: Container(
          height: 11,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: LinearGradient(
              begin: Alignment(x - .6, 0),
              end: Alignment(x + .6, 0),
              colors: [c.line, brilho, c.line],
            ),
          ),
        ),
      );
      return Column(
        key: const ValueKey('skeleton'),
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          barra(1),
          barra(.92),
          barra(.6),
          const SizedBox(height: 2),
          Text(tr('Montando a resposta…'), style: TextStyle(color: c.muted, fontSize: 12)),
        ],
      );
    },
  );
}

/// Altura do pulo (0 a 1) do ponto [i] no momento [t] do ciclo (0 a 1).
/// Cada ponto começa 0,15 do ciclo depois do anterior e pula por 0,4 do ciclo.
double _pulo(double t, int i) {
  final fase = (t - i * .15) % 1;
  if (fase > .4) return 0;
  return math.sin(fase / .4 * math.pi);
}
