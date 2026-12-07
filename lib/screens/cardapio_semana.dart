import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/alimentos.dart';
import '../logic/cardapio_semana.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';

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
        title: const Text('Cardápio da semana'),
        actions: [
          if (cd != null)
            IconButton(
              tooltip: 'Copiar cardápio e lista',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: cd.texto));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copiado! Cole no app do mercado ou no WhatsApp.')));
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
                        const IconeQuadro(Icons.savings_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [const Sobre('Compra da semana'), Titulo(reais(cd.total), size: 26)],
                          ),
                        ),
                        Pill(cd.cabe ? 'Cabe no orçamento' : 'Passa do orçamento', tom: cd.cabe ? TomPill.ok : TomPill.warn),
                      ],
                    ),
                    CampoSalva(
                      valor: fmtReais(s.prefsCardapio.orcamento),
                      rotulo: 'Seu orçamento para a semana',
                      sufixo: 'R\$',
                      teclado: tecladoDecimal,
                      onSalvar: (v) {
                        final n = double.tryParse(v.replaceAll(',', '.').trim());
                        if (n != null && n > 0) _mudar((p) => p.orcamento = n);
                      },
                    ),
                    Pequeno(
                      'Por dia: ~${cd.dia.prot.round()} g de proteína (meta ${cd.protMeta} g) e ~${cd.dia.kcal.round()} kcal (meta ${cd.kcalMeta}).'
                      '${rx == null ? ' Faça a avaliação para o app usar as suas metas.' : ''}',
                      muted: true,
                    ),
                    for (final a in cd.avisos) Nota(a, aviso: true),
                  ],
                ),
                const Secao('Todo dia (seg a dom)'),
                Pequeno(
                  'O mesmo cardápio na semana toda deixa a compra mais barata e o preparo mais fácil (dá para cozinhar 2–3 dias de uma vez).',
                  muted: true,
                ),
                for (final r in cd.refeicoes)
                  Cartao(
                    gap: 10,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Titulo(r.nome, size: 16)),
                          Pill('${r.total.prot.round()} g prot.', tom: TomPill.ok),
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
                  'Pode trocar: 150 g de frango ≈ 5 ovos (≈ 42 g de proteína). Tempere com alho, cebola e ervas; sal com moderação.',
                  icone: Icons.swap_horiz_rounded,
                ),
                Secao('Lista de compras (7 dias)'),
                Cartao(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  gap: 0,
                  children: [
                    for (final l in cd.compras)
                      ListTile(
                        onTap: () => _editarPreco(l.item),
                        title: Text(l.item.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${l.quantidadeTxt}\n${reais(s.prefsCardapio.preco(l.item))} cada${_conferido(l.item) ? '' : ' · preço estimado'}'),
                        isThreeLine: true,
                        trailing: Text(
                          reais(l.custo),
                          style: TextStyle(fontWeight: FontWeight.w800, color: c.accentDeep, fontSize: 15),
                        ),
                      ),
                  ],
                ),
                Pequeno(
                  'Toque num item para colocar o preço do seu mercado. As quantidades já contam o que o arroz e o feijão crescem e o osso do frango.',
                  muted: true,
                ),
                const Secao('O que entra no cardápio'),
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
                  'Valores nutricionais da Tabela TACO (leite: USDA). Não substitui um nutricionista; se tiver alguma doença ou restrição, procure um.',
                  muted: true,
                ),
              ], 14),
            ),
    );
  }

  bool _conferido(ItemMercado m) => m.precoConferido || s.prefsCardapio.precos.containsKey(m.id);

  Future<void> _editarPreco(ItemMercado m) async {
    final ctl = TextEditingController(text: fmtReais(s.prefsCardapio.preco(m)));
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Preço: ${m.nome}'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: tecladoDecimal,
          decoration: InputDecoration(labelText: 'Preço de ${m.embalagem}', prefixText: 'R\$ '),
          onSubmitted: (t) => Navigator.pop(ctx, t),
        ),
        actions: [
          if (s.prefsCardapio.precos.containsKey(m.id)) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Voltar ao padrão')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Salvar')),
        ],
      ),
    );
    ctl.dispose();
    if (v == null) return;
    if (v.isEmpty) return _mudar((p) => p.precos.remove(m.id));
    final n = double.tryParse(v.replaceAll(',', '.').trim());
    if (n != null && n > 0) _mudar((p) => p.precos[m.id] = n);
  }
}

String fmtReais(double v) => v.toStringAsFixed(2).replaceAll('.', ',');
