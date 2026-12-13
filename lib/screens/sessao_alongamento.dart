import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/alongamentos.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';
import '../l10n/tr.dart';

/// Alongamento guiado: uma posição por vez, 30 s cada (dos dois lados quando precisa).
class SessaoAlongamento extends StatefulWidget {
  final Diario s;
  final String k;
  final bool depoisDoCardio;
  const SessaoAlongamento({super.key, required this.s, required this.k, this.depoisDoCardio = false});
  @override
  State<SessaoAlongamento> createState() => _SessaoAlongamentoState();
}

class _SessaoAlongamentoState extends State<SessaoAlongamento> {
  // Cada passo = (posição, lado). Lado 0 = único, 1 = direito, 2 = esquerdo.
  late final List<(Alongamento, int)> passos = [
    for (final a in alongamentos)
      if (a.doisLados) ...[(a, 1), (a, 2)] else (a, 0),
  ];
  int i = 0;
  int restante = 0;
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _iniciar() {
    _t?.cancel();
    setState(() => restante = passos[i].$1.segundos);
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => restante--);
      if (restante <= 0) {
        t.cancel();
        HapticFeedback.heavyImpact();
        SystemSound.play(SystemSoundType.alert);
        _proximo(auto: true);
      }
    });
  }

  void _proximo({bool auto = false}) {
    _t?.cancel();
    final a = passos[i].$1;
    widget.s.alterar(widget.k, (d) {
      if (!d.alongFeitos.contains(a.id)) d.alongFeitos.add(a.id);
    });
    if (i >= passos.length - 1) return _fim();
    setState(() {
      i++;
      restante = 0;
    });
    if (auto) Future.delayed(const Duration(seconds: 2), () => mounted && restante == 0 ? _iniciar() : null);
  }

  void _fim() {
    widget.s.alterar(widget.k, (d) {
      d.along = true;
      if (d.status == null) {
        d.tipo ??= 'cardio';
        d.status = 'comecou';
        d.inicio = agoraHM();
      }
    });
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.self_improvement_rounded, size: 40, color: context.cores.accent),
        title: Text(tr('Alongamento concluído!')),
        content: Text(widget.depoisDoCardio ? tr('Cardio e alongamento de hoje feitos. Ótimo trabalho!') : tr('Corpo solto e pronto para recuperar.')),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: Text(tr('Fechar')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final (a, lado) = passos[i];
    final total = a.segundos, rodando = _t?.isActive ?? false;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Alongamento'), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Text(tr('Passo {0} de {1}', [i + 1, passos.length]), style: TextStyle(fontSize: 12.5, color: c.muted)),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Barra(i / passos.length, altura: 6)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: espacar([
          Row(
            children: [
              Expanded(child: Titulo(a.nome, size: 24)),
              if (lado > 0) Pill(lado == 1 ? tr('lado direito') : tr('lado esquerdo'), tom: TomPill.ok),
            ],
          ),
          Pequeno(tr('Alonga: {0}', [a.alvo]), muted: true),
          Container(
            height: 190,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(20)),
            child: a.pose != null
                ? Center(child: PoseSimples(a.pose!))
                : Center(child: IconeQuadro(Icons.self_improvement_rounded, tam: 90, fundo: c.surface)),
          ),
          Cartao(
            gap: 10,
            children: [
              for (var p = 0; p < a.passos.length; p++)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                      child: Text(
                        '${p + 1}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c.accentDeep),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: Text(a.passos[p], style: const TextStyle(fontSize: 14.5, height: 1.4))),
                  ],
                ),
              Pequeno(tr('Sem balançar e sem dor: só uma tensão confortável.'), muted: true),
            ],
          ),
        ], 14),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: rodando ? restante / total : 0,
                        strokeWidth: 6,
                        backgroundColor: c.surface2,
                        color: c.accent,
                      ),
                    ),
                    Text(rodando ? '$restante' : '${total}s', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: rodando ? null : _iniciar,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(rodando ? tr('Segure…') : tr('Iniciar {0}s', [total])),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: () => _proximo(), child: Text(i >= passos.length - 1 ? tr('Concluir') : tr('Próximo'))),
            ],
          ),
        ),
      ),
    );
  }
}
