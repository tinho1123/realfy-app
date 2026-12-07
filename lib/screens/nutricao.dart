import 'package:material_ui/material_ui.dart';

import '../logic/nutricao.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../servicos/compras.dart';
import '../servicos/fotos.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/agua.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';
import 'monte_nutricao.dart';
import 'refeicao_foto.dart';

/// Aba Nutrição: proteína do dia, água, refeições, atalhos e cardápio.
class TelaNutricao extends StatelessWidget {
  final Diario s;
  final String k;
  const TelaNutricao({super.key, required this.s, required this.k});

  void _add(String desc, int prot, String hora) =>
      s.alterar(k, (d) => d.refeicoes.add(Refeicao(id: DateTime.now().microsecondsSinceEpoch.toRadixString(36), hora: hora, desc: desc, prot: prot)));

  @override
  Widget build(BuildContext context) {
    final c = context.cores, d = s.dia(k);
    final ms = [...d.refeicoes]..sort((a, b) => a.hora.compareTo(b.hora));
    final p = d.proteina, falta = (protMin - p).clamp(0, 999);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFoto(context),
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text('Refeição', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        children: espacar([
          const Titulo('Nutrição', size: 30),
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
                            Text('gramas', style: TextStyle(fontSize: 11, color: c.muted)),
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
                        const Sobre('Proteína hoje'),
                        const SizedBox(height: 4),
                        Titulo(falta > 0 ? 'Faltam $falta g' : 'Meta batida!', size: 22),
                        const SizedBox(height: 4),
                        Pequeno('Meta diária: $protMin–$protMax g${rx != null ? ' · ${rx!.kcal} kcal' : ''}', muted: true),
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
              if (falta > 0) Nota('Ideias rápidas: 3 ovos = 18 g · 150 g de frango = 42 g · 1 copo de leite = 6 g.', icone: Icons.egg_alt_outlined),
            ],
          ),
          CartaoAgua(s: s, k: k),
          const Secao('Atalhos rápidos'),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final a in plano.atalhos)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      avatar: Icon(Icons.add_rounded, size: 18, color: c.accentDeep),
                      label: Text('${a.d} · ${a.p} g', style: const TextStyle(fontWeight: FontWeight.w600)),
                      onPressed: () {
                        _add(a.d, a.p, agoraHM());
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${a.d} adicionado (+${a.p} g)')));
                      },
                    ),
                  ),
              ],
            ),
          ),
          Secao(
            'Refeições de hoje',
            acao: TextButton.icon(onPressed: () => _novaRefeicao(context), icon: const Icon(Icons.edit_note_rounded), label: const Text('Só escrever')),
          ),
          if (ms.isEmpty)
            Cartao(
              children: [
                Row(
                  children: [
                    const IconeQuadro(Icons.free_breakfast_outlined),
                    const SizedBox(width: 12),
                    Expanded(child: Pequeno('Nada registrado ainda. Comece pelo café: pão de queijo + 2 ovos cozidos dá uns 16 g.', muted: true)),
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
                          if (m.fotos.isNotEmpty) m.fotos.length == 1 ? '1 foto' : '${m.fotos.length} fotos',
                          if (m.modo == 'ia') 'com IA',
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
          if (ms.isNotEmpty) Pequeno('Toque numa refeição com foto para somar outra foto ou corrigir. Arraste para a esquerda para apagar.', muted: true),
          const Secao('Últimos 7 dias'),
          Cartao(
            children: [Barras7(k: k, valor: (dk) => protDia(s.dias, dk).toDouble(), meta: protMin.toDouble())],
          ),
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
                            const Flexible(child: Titulo('Monte sua nutrição', size: 16)),
                            if (!s.liberado(produtoMonteSuaNutricao)) ...[
                              const SizedBox(width: 8),
                              const Pill('pagamento único', icone: Icons.lock_outline_rounded),
                            ],
                          ],
                        ),
                        Pequeno(
                          s.planoNutricao != null ? 'Ver o seu plano alimentar do mês' : 'A IA monta o seu plano alimentar do mês, com lista de compras',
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
          const Secao('Cardápio do plano'),
          Cartao(
            gap: 14,
            children: [
              for (final item in plano.cardapio)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 4,
                      height: 40,
                      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(4)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item[0], style: const TextStyle(fontWeight: FontWeight.w800)),
                          Pequeno(item[1], muted: true),
                        ],
                      ),
                    ),
                    Pill(item[2], tom: TomPill.ok),
                  ],
                ),
              Pequeno('Valores de proteína aproximados. Base barata: ovos, frango, arroz, banana, cenoura.', muted: true),
            ],
          ),
        ], 14),
      ),
    );
  }

  void _abrirFoto(BuildContext context, {Refeicao? editar}) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => TelaRefeicaoFoto(s: s, k: k, editar: editar),
    ),
  );

  Future<void> _novaRefeicao(BuildContext context) async {
    final desc = TextEditingController(), prot = TextEditingController();
    var hora = agoraHM();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: espacar([
              const Titulo('Nova refeição', size: 22),
              TextField(
                controller: desc,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'O que você comeu?', hintText: 'Ex.: arroz, feijão e 150 g de frango'),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: prot,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Proteína', suffixText: 'g'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final t = await showTimePicker(context: ctx, initialTime: TimeOfDay.now());
                        if (t != null) set(() => hora = '${pad(t.hour)}:${pad(t.minute)}');
                      },
                      icon: const Icon(Icons.schedule_rounded),
                      label: Text(hora),
                    ),
                  ),
                ],
              ),
              Pequeno('Não sabe a proteína? Use os atalhos como referência: 100 g de frango ≈ 28 g, 1 ovo ≈ 6 g.', muted: true),
              FilledButton(
                onPressed: () {
                  final pr = num_(prot.text);
                  if (desc.text.trim().isEmpty || pr == null) return;
                  _add(desc.text.trim(), pr.round(), hora);
                  Navigator.pop(ctx);
                },
                child: const Text('Salvar refeição'),
              ),
            ], 14),
          ),
        ),
      ),
    );
  }
}
