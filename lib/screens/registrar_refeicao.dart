import 'package:material_ui/material_ui.dart';

import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'refeicao_foto.dart';
import '../l10n/tr.dart';

/// Um botão só para registrar refeição: escolhe entre foto, toque rápido ou escrever.
Future<void> abrirRegistroRefeicao(BuildContext context, Diario s, String k) async {
  final escolha = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Titulo(tr('Registrar refeição'), size: 22),
            const SizedBox(height: 4),
            Pequeno(tr('Escolha o jeito mais fácil agora.'), muted: true),
            const SizedBox(height: 14),
            _OpcaoRegistro(Icons.photo_camera_outlined, tr('Tirar foto do prato'), tr('O app ajuda a estimar a proteína'), () => Navigator.pop(ctx, 'foto')),
            _OpcaoRegistro(Icons.bolt_rounded, tr('Toque rápido'), tr('Ovos, frango, leite e outros comuns'), () => Navigator.pop(ctx, 'rapido')),
            _OpcaoRegistro(Icons.edit_note_rounded, tr('Escrever'), tr('Descreva e informe a proteína'), () => Navigator.pop(ctx, 'escrever')),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || escolha == null) return;
  switch (escolha) {
    case 'foto':
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => TelaRefeicaoFoto(s: s, k: k),
        ),
      );
    case 'rapido':
      await _toqueRapido(context, s, k);
    case 'escrever':
      await escreverRefeicao(context, s, k);
  }
}

void _addRefeicao(Diario s, String k, String desc, int prot, String hora) =>
    s.alterar(k, (d) => d.refeicoes.add(Refeicao(id: DateTime.now().microsecondsSinceEpoch.toRadixString(36), hora: hora, desc: desc, prot: prot)));

class _OpcaoRegistro extends StatelessWidget {
  final IconData icone;
  final String titulo, sub;
  final VoidCallback onTap;
  const _OpcaoRegistro(this.icone, this.titulo, this.sub, this.onTap);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Cartao(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            IconeQuadro(icone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Titulo(titulo, size: 16), Pequeno(sub, muted: true)]),
            ),
            Icon(Icons.chevron_right_rounded, color: context.cores.muted),
          ],
        ),
      ],
    ),
  );
}

Future<void> _toqueRapido(BuildContext context, Diario s, String k) => showModalBottomSheet(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .75),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Titulo(tr('Toque rápido'), size: 22),
          const SizedBox(height: 4),
          Pequeno(tr('Toque no que você comeu para somar à proteína de hoje.'), muted: true),
          const SizedBox(height: 10),
          for (final a in plano.atalhos)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: ctx.cores.accentSoft,
                child: Icon(Icons.add_rounded, color: ctx.cores.accentDeep),
              ),
              title: Text(a.d, style: const TextStyle(fontWeight: FontWeight.w700)),
              trailing: Text(
                '${a.p} g',
                style: TextStyle(fontWeight: FontWeight.w800, color: ctx.cores.accentDeep),
              ),
              onTap: () {
                _addRefeicao(s, k, a.d, a.p, agoraHM());
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('{0} adicionado (+{1} g)', [a.d, a.p]))));
              },
            ),
        ],
      ),
    ),
  ),
);

/// Registrar refeição escrevendo a descrição e a proteína.
Future<void> escreverRefeicao(BuildContext context, Diario s, String k) async {
  final desc = TextEditingController(), prot = TextEditingController();
  var hora = agoraHM();
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: espacar([
            Titulo(tr('Nova refeição'), size: 22),
            TextField(
              controller: desc,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: tr('O que você comeu?'), hintText: tr('Ex.: arroz, feijão e 150 g de frango')),
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: prot,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: tr('Proteína'), suffixText: 'g'),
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
            Pequeno(tr('Não sabe a proteína? Referência: 100 g de frango ≈ 28 g, 1 ovo ≈ 6 g.'), muted: true),
            FilledButton(
              onPressed: () {
                final pr = num_(prot.text);
                if (desc.text.trim().isEmpty || pr == null) return;
                _addRefeicao(s, k, desc.text.trim(), pr.round(), hora);
                Navigator.pop(ctx);
              },
              child: Text(tr('Salvar refeição')),
            ),
          ], 14),
        ),
      ),
    ),
  );
}
