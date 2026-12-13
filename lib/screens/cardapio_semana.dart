import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/alimentos.dart';
import '../logic/cardapio_semana.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'refeicao_foto.dart' show Linha3Macros;
import '../l10n/tr.dart';

/// Metas usadas no cardápio: as da avaliação (meio da faixa de proteína) ou um padrão até a pessoa fazer a avaliação.
(int, int) metasCardapio() => (((protMin + protMax) / 2).round(), rx?.kcal ?? 2400);

/// Cardápio montado com as metas e as preferências salvas. Nulo se a tabela de alimentos ainda não carregou.
CardapioSemana? cardapioAtual(Diario s) {
  if (!Alimentos.carregado) return null;
  final (p, k) = metasCardapio();
  return montarCardapio(protMeta: p, kcalMeta: k, prefs: s.prefsCardapio);
}

void abrirCardapioSemana(BuildContext context, Diario s) => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaCardapioSemana(s: s)));

/// Cardápio da semana com lista de compras barata (grátis, montado por regras, sem IA).
class TelaCardapioSemana extends StatefulWidget {
  final Diario s;
  const TelaCardapioSemana({super.key, required this.s});
  @override
  State<TelaCardapioSemana> createState() => _TelaCardapioSemanaState();
}

class _TelaCardapioSemanaState extends State<TelaCardapioSemana> {
  bool _carregado = Alimentos.carregado;
  Diario get s => widget.s;

  @override
  void initState() {
    super.initState();
    if (!_carregado) Alimentos.carregar().then((_) => mounted ? setState(() => _carregado = true) : null);
  }

  void _mudar(void Function(PrefsCardapio p) f) {
    final p = PrefsCardapio.fromJson(s.prefsCardapio.toJson());
    f(p);
    s.setPrefsCardapio(p);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final cd = _carregado ? cardapioAtual(s) : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Cardápio da semana')),
        actions: [
          if (cd != null)
            IconButton(
              tooltip: tr('Copiar cardápio e lista'),
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: cd.texto));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Copiado! Cole no app do mercado ou no WhatsApp.'))));
              },
            ),
        ],
      ),
      body: cd == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              children: espacar([
                Cartao(
                  children: [
                    Row(
                      children: [
                        const IconeQuadro(Icons.restaurant_menu_rounded),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Sobre(tr('Por dia')),
                              Titulo(tr('{0} g de proteína', [cd.dia.prot.round()]), size: 22),
                              Pequeno('${cd.dia.kcal.round()} kcal', muted: true),
                            ],
                          ),
                        ),
                      ],
                    ),
                    Linha3Macros(cd.dia),
                    Pequeno(
                      tr('Meta: {0} g de proteína e {1} kcal.{2}', [
                        cd.protMeta,
                        cd.kcalMeta,
                        rx == null ? tr(' Faça a avaliação para o app usar as suas metas.') : '',
                      ]),
                      muted: true,
                    ),
                    for (final a in cd.avisos) Nota(a, aviso: true),
                  ],
                ),
                Secao(tr('Todo dia (seg a dom)')),
                Pequeno(tr('O mesmo cardápio na semana toda deixa a compra e o preparo mais fáceis (dá para cozinhar 2–3 dias de uma vez).'), muted: true),
                for (final r in cd.refeicoes)
                  Cartao(
                    gap: 10,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Titulo(r.nome, size: 16)),
                          Pill(tr('{0} g prot.', [r.total.prot.round()]), tom: TomPill.ok),
                        ],
                      ),
                      for (final i in r.itens)
                        Row(
                          children: [
                            Container(
                              width: 4,
                              height: 32,
                              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(4)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(i.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Pequeno(i.medida, muted: true),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                Nota(
                  tr('Pode trocar: 150 g de frango (~43 g de proteína) ≈ 6 ovos (~40 g). Tempere com alho, cebola e ervas; sal com moderação.'),
                  icone: Icons.swap_horiz_rounded,
                ),
                Secao(tr('Lista de compras (7 dias)')),
                Cartao(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  gap: 0,
                  children: [
                    for (final l in cd.compras)
                      ListTile(
                        title: Text(l.item.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(l.quantidadeTxt),
                      ),
                  ],
                ),
                Pequeno(tr('As quantidades já contam o que o arroz e o feijão crescem e o osso do frango.'), muted: true),
                Secao(tr('O que entra no cardápio')),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in mercadoPadrao)
                      FilterChip(
                        label: Text(m.nome),
                        selected: s.prefsCardapio.usa(m.id),
                        onSelected: (v) => _mudar((p) => v ? p.fora.remove(m.id) : p.fora.add(m.id)),
                      ),
                  ],
                ),
                Pequeno(
                  tr('Valores nutricionais da Tabela TACO (leite: USDA). Não substitui um nutricionista; se tiver alguma doença ou restrição, procure um.'),
                  muted: true,
                ),
              ], 14),
            ),
    );
  }
}
