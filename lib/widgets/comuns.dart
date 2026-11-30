import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'tema.dart';

/// Peças visuais reutilizadas em todas as telas.
class Cartao extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets padding;
  final Color? cor;
  final VoidCallback? onTap;
  final double gap;
  const Cartao({super.key, required this.children, this.padding = const EdgeInsets.all(18), this.cor, this.onTap, this.gap = 12});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final corpo = Padding(
      padding: padding,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: espacar(children, gap)),
    );
    return Container(
      decoration: BoxDecoration(
        color: cor ?? c.surface,
        borderRadius: BorderRadius.circular(20),
        border: dark ? Border.all(color: c.line) : null,
        boxShadow: [BoxShadow(color: c.sombra, blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null ? corpo : InkWell(borderRadius: BorderRadius.circular(20), onTap: onTap, child: corpo),
      ),
    );
  }
}

List<Widget> espacar(List<Widget> ws, double g) => [
  for (var i = 0; i < ws.length; i++) ...[if (i > 0) SizedBox(height: g), ws[i]],
];

class Titulo extends StatelessWidget {
  final String t;
  final double size;
  final Color? cor;
  const Titulo(this.t, {super.key, this.size = 19, this.cor});
  @override
  Widget build(BuildContext context) => Text(
    t,
    style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, height: 1.15, letterSpacing: -.3, color: cor),
  );
}

class Sobre extends StatelessWidget {
  final String t;
  final Color? cor;
  const Sobre(this.t, {super.key, this.cor});
  @override
  Widget build(BuildContext context) => Text(
    t.toUpperCase(),
    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: 1.1, color: cor ?? context.cores.accent),
  );
}

class Pequeno extends StatelessWidget {
  final String t;
  final bool muted;
  final Color? cor;
  const Pequeno(this.t, {super.key, this.muted = false, this.cor});
  @override
  Widget build(BuildContext context) => Text(t, style: TextStyle(fontSize: 13.5, height: 1.45, color: cor ?? (muted ? context.cores.muted : null)));
}

/// Título de seção dentro de uma aba.
class Secao extends StatelessWidget {
  final String t;
  final Widget? acao;
  const Secao(this.t, {super.key, this.acao});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6, left: 2, right: 2),
    child: Row(
      children: [
        Expanded(child: Titulo(t, size: 18)),
        ?acao,
      ],
    ),
  );
}

enum TomPill { normal, ok, warn, cheio }

class Pill extends StatelessWidget {
  final String t;
  final TomPill tom;
  final IconData? icone;
  const Pill(this.t, {super.key, this.tom = TomPill.normal, this.icone});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final (bg, fg) = switch (tom) {
      TomPill.ok => (c.okSoft, c.accentDeep),
      TomPill.warn => (c.warnSoft, c.warn),
      TomPill.cheio => (c.accent, c.accentInk),
      _ => (c.surface2, c.muted),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icone != null) ...[Icon(icone, size: 14, color: fg), const SizedBox(width: 4)],
          Text(
            t,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}

class Nota extends StatelessWidget {
  final String t;
  final bool aviso;
  final IconData? icone;
  const Nota(this.t, {super.key, this.aviso = false, this.icone});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: aviso ? c.warnSoft : c.accentSoft, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone ?? (aviso ? Icons.warning_amber_rounded : Icons.lightbulb_outline), size: 20, color: aviso ? c.warn : c.accentDeep),
          const SizedBox(width: 10),
          Expanded(child: Text(t, style: const TextStyle(fontSize: 14, height: 1.4))),
        ],
      ),
    );
  }
}

class Barra extends StatelessWidget {
  final double frac;
  final double altura;
  const Barra(this.frac, {super.key, this.altura = 8});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: LinearProgressIndicator(
      value: frac.isNaN ? 0 : frac.clamp(0, 1),
      minHeight: altura,
      backgroundColor: context.cores.surface2,
      color: context.cores.accent,
    ),
  );
}

class LinhaEntre extends StatelessWidget {
  final Widget a, b;
  const LinhaEntre(this.a, this.b, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(child: a),
      const SizedBox(width: 8),
      b,
    ],
  );
}

/// Bloco de número grande com rótulo (ex.: 120 g · proteína).
class Metrica extends StatelessWidget {
  final IconData icone;
  final String valor, rotulo;
  final double? progresso;
  final VoidCallback? onTap;
  const Metrica({super.key, required this.icone, required this.valor, required this.rotulo, this.progresso, this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Cartao(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      gap: 6,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(10)),
          child: Icon(icone, size: 19, color: c.accentDeep),
        ),
        const SizedBox(height: 2),
        FittedBox(
          alignment: Alignment.centerLeft,
          fit: BoxFit.scaleDown,
          child: Text(
            valor,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
          ),
        ),
        Text(rotulo, maxLines: 2, style: TextStyle(fontSize: 12, color: c.muted, height: 1.3)),
        if (progresso != null) ...[const SizedBox(height: 4), Barra(progresso!, altura: 6)],
      ],
    );
  }
}

class Linha3 extends StatelessWidget {
  final List<Widget> children;
  const Linha3(this.children, {super.key});
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: children[i])],
      ],
    ),
  );
}

class Link extends StatelessWidget {
  final String t, url;
  const Link(this.t, this.url, {super.key});
  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft, visualDensity: VisualDensity.compact),
    onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    icon: const Icon(Icons.open_in_new, size: 16),
    label: Text(t),
  );
}

/// Ícone dentro de um quadrado arredondado colorido.
class IconeQuadro extends StatelessWidget {
  final IconData icone;
  final double tam;
  final Color? fundo, cor;
  const IconeQuadro(this.icone, {super.key, this.tam = 44, this.fundo, this.cor});
  @override
  Widget build(BuildContext context) => Container(
    width: tam,
    height: tam,
    decoration: BoxDecoration(color: fundo ?? context.cores.accentSoft, borderRadius: BorderRadius.circular(tam * .3)),
    child: Icon(icone, size: tam * .5, color: cor ?? context.cores.accentDeep),
  );
}

/// Campo de texto que salva ao sair do campo (ou ao confirmar) e se atualiza se o valor mudar por fora.
class CampoSalva extends StatefulWidget {
  final String valor;
  final String? dica, rotulo, sufixo;
  final TextInputType? teclado;
  final int linhas;
  final bool centro, grande;
  final ValueChanged<String> onSalvar;
  const CampoSalva({
    super.key,
    required this.valor,
    required this.onSalvar,
    this.dica,
    this.rotulo,
    this.sufixo,
    this.teclado,
    this.linhas = 1,
    this.centro = false,
    this.grande = false,
  });
  @override
  State<CampoSalva> createState() => _CampoSalvaState();
}

class _CampoSalvaState extends State<CampoSalva> {
  late final TextEditingController _c = TextEditingController(text: widget.valor);
  final _f = FocusNode();
  @override
  void initState() {
    super.initState();
    _f.addListener(() {
      if (!_f.hasFocus && _c.text != widget.valor) widget.onSalvar(_c.text);
    });
  }

  @override
  void didUpdateWidget(CampoSalva old) {
    super.didUpdateWidget(old);
    if (!_f.hasFocus && widget.valor != _c.text) _c.text = widget.valor;
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _c,
    focusNode: _f,
    keyboardType: widget.teclado,
    maxLines: widget.linhas,
    textAlign: widget.centro ? TextAlign.center : TextAlign.start,
    style: widget.grande ? const TextStyle(fontSize: 20, fontWeight: FontWeight.w700) : null,
    decoration: InputDecoration(hintText: widget.dica, labelText: widget.rotulo, suffixText: widget.sufixo),
    onSubmitted: (v) => widget.onSalvar(v),
    onTapOutside: (_) => _f.unfocus(),
  );
}

const tecladoDecimal = TextInputType.numberWithOptions(decimal: true);

/// Seletor segmentado simples (ex.: Em jejum | Depois de comer).
class Segmentos<T> extends StatelessWidget {
  final List<(T, String)> opcoes;
  final T valor;
  final ValueChanged<T> onChanged;
  const Segmentos({super.key, required this.opcoes, required this.valor, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          for (final (v, t) in opcoes)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(v),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: v == valor ? c.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: v == valor ? [BoxShadow(color: c.sombra, blurRadius: 6)] : null,
                  ),
                  child: Text(
                    t,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: v == valor ? c.ink : c.muted),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
