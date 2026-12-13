import 'package:material_ui/material_ui.dart';

import '../logic/nutricao.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../servicos/compras.dart';
import '../servicos/fotos.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';
import 'cardapio_semana.dart';
import 'monte_nutricao.dart';
import 'refeicao_foto.dart';
import 'registrar_refeicao.dart';
import '../l10n/tr.dart';

/// Aba Comida: proteína do dia, registrar refeição, refeições de hoje e plano alimentar.
class TelaNutricao extends StatelessWidget {
  final Diario s;
  final String k;
  const TelaNutricao({super.key, required this.s, required this.k});

  @override
  Widget build(BuildContext context) {
    final c = context.cores, d = s.dia(k);
    final ms = [...d.refeicoes]..sort((a, b) => a.hora.compareTo(b.hora));
    final p = d.proteina, falta = (protMin - p).clamp(0, 999);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        children: espacar([
          Titulo(tr('Comida'), size: 30),
          Cartao(
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 96,
                    height: 96,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: CircularProgressIndicator(
                            value: (p / protMin).clamp(0, 1),
                            strokeWidth: 10,
                            backgroundColor: c.surface2,
                            color: c.accent,
                            strokeCap: StrokeCap.round,
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('$p', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                            Text(tr('gramas'), style: TextStyle(fontSize: 11, color: c.muted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Sobre(tr('Proteína hoje')),
                        const SizedBox(height: 4),
                        Titulo(falta > 0 ? tr('Faltam {0} g', [falta]) : tr('Meta batida!'), size: 22),
                        const SizedBox(height: 4),
                        Pequeno(
                          tr('Meta diária: {0}–{1} g{2}', [
                            protMin,
                            protMax,
                            rx != null ? tr(' · {0} kcal', [rx!.kcal]) : '',
                          ]),
                          muted: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (d.macros.kcal > 0) ...[
                const Divider(height: 4),
                if (rx != null) BarraMeta(titulo: faltaKcal(d.macros.kcal, rx!.kcal), valor: d.macros.kcal, meta: rx!.kcal.toDouble(), unidade: 'kcal'),
                Linha3Macros(d.macros),
              ],
              if (falta > 0) Nota(tr('Ideias rápidas: 3 ovos = 18 g · 150 g de frango = 42 g · 1 copo de leite = 6 g.'), icone: Icons.egg_alt_outlined),
            ],
          ),
          FilledButton.icon(onPressed: () => abrirRegistroRefeicao(context, s, k), icon: const Icon(Icons.add_rounded), label: Text(tr('Registrar refeição'))),
          Secao(tr('Refeições de hoje')),
          if (ms.isEmpty)
            Cartao(
              children: [
                Row(
                  children: [
                    const IconeQuadro(Icons.free_breakfast_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Pequeno(tr('Nada registrado ainda. Toque em Registrar refeição. Ex.: pão de queijo + 2 ovos cozidos dá uns 16 g.'), muted: true),
                    ),
                  ],
                ),
              ],
            )
          else
            Cartao(
              padding: const EdgeInsets.symmetric(vertical: 6),
              gap: 0,
              children: [
                for (final m in ms)
                  Dismissible(
                    key: ValueKey(m.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      color: c.warnSoft,
                      child: Icon(Icons.delete_outline, color: c.warn),
                    ),
                    onDismissed: (_) {
                      s.alterar(k, (x) => x.refeicoes.removeWhere((r) => r.id == m.id));
                      for (final f in m.fotos) {
                        Fotos.apagar(f);
                      }
                    },
                    child: ListTile(
                      onTap: m.itens.isEmpty ? null : () => _abrirFoto(context, editar: m),
                      leading: CircleAvatar(
                        backgroundColor: c.surface2,
                        child: Text(
                          m.hora.split(':').first,
                          style: TextStyle(fontWeight: FontWeight.w800, color: c.ink),
                        ),
                      ),
                      title: Text(
                        m.desc,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        [
                          m.hora,
                          if (m.kcal != null) '${m.kcal!.round()} kcal',
                          if (m.fotos.isNotEmpty) m.fotos.length == 1 ? tr('1 foto') : '${m.fotos.length} fotos',
                          if (m.modo == 'ia') tr('com IA'),
                        ].join(' · '),
                      ),
                      trailing: Text(
                        '${m.prot} g',
                        style: TextStyle(fontWeight: FontWeight.w800, color: c.accentDeep, fontSize: 15),
                      ),
                    ),
                  ),
              ],
            ),
          if (ms.isNotEmpty) Pequeno(tr('Toque numa refeição com foto para somar outra foto ou corrigir. Arraste para a esquerda para apagar.'), muted: true),
          Secao(tr('Plano alimentar')),
          Cartao(
            onTap: () => abrirMonteSuaNutricao(context, s, k),
            children: [
              Row(
                children: [
                  const IconeQuadro(Icons.restaurant_menu_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: Titulo(tr('Monte sua nutrição'), size: 16)),
                            if (!s.liberado(produtoMonteSuaNutricao)) ...[const SizedBox(width: 8), Pill(tr('Premium'), icone: Icons.lock_outline_rounded)],
                          ],
                        ),
                        Pequeno(
                          s.planoNutricao != null
                              ? tr('Ver o seu plano alimentar do mês')
                              : tr('A IA monta o seu plano alimentar do mês, com lista de compras'),
                          muted: true,
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.muted),
                ],
              ),
            ],
          ),
          Cartao(
            onTap: () => abrirCardapioSemana(context, s),
            children: [
              Row(
                children: [
                  const IconeQuadro(Icons.shopping_cart_outlined),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Titulo(tr('Cardápio da semana'), size: 16), Pequeno(_resumoCardapio(), muted: true)],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.muted),
                ],
              ),
            ],
          ),
          Secao(tr('Últimos 7 dias')),
          Cartao(
            children: [Barras7(k: k, valor: (dk) => protDia(s.dias, dk).toDouble(), meta: protMin.toDouble())],
          ),
        ], 14),
      ),
    );
  }

  String _resumoCardapio() {
    final cd = cardapioAtual(s);
    if (cd == null) return tr('O que comer na semana e a lista de compras');
    return tr('~{0} g de proteína e ~{1} kcal por dia, com lista de compras', [cd.dia.prot.round(), cd.dia.kcal.round()]);
  }

  void _abrirFoto(BuildContext context, {Refeicao? editar}) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => TelaRefeicaoFoto(s: s, k: k, editar: editar),
    ),
  );
}
