import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'tema.dart';

/// Peças visuais reutilizadas em todas as telas.
class Cartao extends StatelessWidget {
  final List<Widget> children;
  const Cartao({super.key, required this.children});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _gap(children, 12)),
    );
  }
}

List<Widget> _gap(List<Widget> ws, double g) => [
  for (var i = 0; i < ws.length; i++) ...[if (i > 0) SizedBox(height: g), ws[i]],
];

class Titulo extends StatelessWidget {
  final String t;
  final double size;
  const Titulo(this.t, {super.key, this.size = 20});
  @override
  Widget build(BuildContext context) => Text(
    t,
    style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, height: 1.15, letterSpacing: -.2),
  );
}

class Sobre extends StatelessWidget {
  final String t;
  const Sobre(this.t, {super.key});
  @override
  Widget build(BuildContext context) => Text(
    t.toUpperCase(),
    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2, color: context.cores.accent),
  );
}

class Pequeno extends StatelessWidget {
  final String t;
  final bool muted;
  const Pequeno(this.t, {super.key, this.muted = false});
  @override
  Widget build(BuildContext context) => Text(t, style: TextStyle(fontSize: 13, height: 1.45, color: muted ? context.cores.muted : null));
}

enum TomPill { normal, ok, warn }

class Pill extends StatelessWidget {
  final String t;
  final TomPill tom;
  const Pill(this.t, {super.key, this.tom = TomPill.normal});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final (bg, fg) = switch (tom) {
      TomPill.ok => (c.okSoft, c.ok),
      TomPill.warn => (c.warnSoft, c.warn),
      _ => (c.accentSoft, c.ink),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Text(
        t,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

class Nota extends StatelessWidget {
  final String t;
  final bool aviso;
  const Nota(this.t, {super.key, this.aviso = false});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: aviso ? context.cores.warnSoft : context.cores.accentSoft, borderRadius: BorderRadius.circular(8)),
    child: Text(t, style: const TextStyle(fontSize: 14, height: 1.4)),
  );
}

class Barra extends StatelessWidget {
  final double frac;
  const Barra(this.frac, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(99),
    child: LinearProgressIndicator(value: frac.clamp(0, 1), minHeight: 8, backgroundColor: context.cores.accentSoft, color: context.cores.accent),
  );
}

class LinhaEntre extends StatelessWidget {
  final Widget a, b;
  const LinhaEntre(this.a, this.b, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 8),
      b,
    ],
  );
}

class Bloco extends StatelessWidget {
  final String valor, rotulo;
  final VoidCallback? onTap;
  final double? barra;
  const Bloco(this.valor, this.rotulo, {super.key, this.onTap, this.barra});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: c.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                child: Text(
                  valor,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
              Text(rotulo, style: TextStyle(fontSize: 12, color: c.muted)),
              if (barra != null) ...[const SizedBox(height: 6), Barra(barra!)],
            ],
          ),
        ),
      ),
    );
  }
}

class Blocos extends StatelessWidget {
  final List<Widget> children;
  const Blocos(this.children, {super.key});
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: children[i])],
      ],
    ),
  );
}

class Link extends StatelessWidget {
  final String t, url;
  const Link(this.t, this.url, {super.key});
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
    child: Text(
      t,
      style: TextStyle(fontSize: 13, color: context.cores.accent, decoration: TextDecoration.underline, decorationColor: context.cores.accent),
    ),
  );
}

/// Campo de texto que salva ao sair do campo (ou ao confirmar) e se atualiza se o valor mudar por fora.
class CampoSalva extends StatefulWidget {
  final String valor;
  final String? dica, rotulo;
  final TextInputType? teclado;
  final int linhas;
  final bool centro, senha;
  final ValueChanged<String> onSalvar;
  const CampoSalva({
    super.key,
    required this.valor,
    required this.onSalvar,
    this.dica,
    this.rotulo,
    this.teclado,
    this.linhas = 1,
    this.centro = false,
    this.senha = false,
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
    obscureText: widget.senha,
    textAlign: widget.centro ? TextAlign.center : TextAlign.start,
    decoration: InputDecoration(hintText: widget.dica, labelText: widget.rotulo),
    onSubmitted: (v) => widget.onSalvar(v),
    onTapOutside: (_) => _f.unfocus(),
  );
}

const tecladoDecimal = TextInputType.numberWithOptions(decimal: true);
