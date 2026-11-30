import 'package:material_ui/material_ui.dart';

import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';

class TelaComida extends StatefulWidget {
  final Diario s;
  final String k;
  const TelaComida({super.key, required this.s, required this.k});
  @override
  State<TelaComida> createState() => _TelaComidaState();
}

class _TelaComidaState extends State<TelaComida> {
  final _hora = TextEditingController(text: agoraHM()), _prot = TextEditingController(), _desc = TextEditingController();
  String _msg = '';

  void _add(String desc, int prot, String hora) => widget.s.alterar(
    widget.k,
    (d) => d.refeicoes.add(Refeicao(id: DateTime.now().microsecondsSinceEpoch.toRadixString(36), hora: hora, desc: desc, prot: prot)),
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.s, k = widget.k, d = s.dia(k), c = context.cores;
    final ms = [...d.refeicoes]..sort((a, b) => a.hora.compareTo(b.hora));
    final p = d.proteina, falta = (plano.protMin - p).clamp(0, 999);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Cartao(
          children: [
            LinhaEntre(
              Titulo('$p g de proteína', size: 24),
              Pill('meta ${plano.protMin}–${plano.protMax} g', tom: p >= plano.protMin ? TomPill.ok : TomPill.normal),
            ),
            Barra(p / plano.protMax),
            Pequeno(
              falta > 0
                  ? 'Faltam $falta g para o mínimo. 3 ovos = 18 g, 150 g de frango = 42 g.'
                  : p > plano.protMax
                  ? 'Passou de ${plano.protMax} g, tudo bem. Não precisa mais que isso.'
                  : 'Meta do dia batida.',
              muted: true,
            ),
          ],
        ),
        Cartao(
          children: [
            const Titulo('Registrar refeição'),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: TextField(
                    controller: _hora,
                    readOnly: true,
                    decoration: const InputDecoration(labelText: 'Hora'),
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                      if (t != null) _hora.text = '${pad(t.hour)}:${pad(t.minute)}';
                    },
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _prot,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Proteína (g)', hintText: 'Ex.: 30'),
                  ),
                ),
              ],
            ),
            TextField(
              controller: _desc,
              decoration: const InputDecoration(labelText: 'O que comeu', hintText: 'Ex.: 4 colheres de arroz, 150 g de frango'),
            ),
            FilledButton(
              onPressed: () {
                final pr = num_(_prot.text);
                if (_desc.text.trim().isEmpty) return setState(() => _msg = 'Escreva o que comeu.');
                if (pr == null) return setState(() => _msg = 'Informe a proteína em gramas (veja os atalhos).');
                _add(_desc.text.trim(), pr.round(), _hora.text);
                _desc.clear();
                _prot.clear();
                setState(() => _msg = '');
                FocusScope.of(context).unfocus();
              },
              child: const Text('Adicionar'),
            ),
            if (_msg.isNotEmpty) Pequeno(_msg, muted: true),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(
                'Atalhos (valores aproximados)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.accent),
              ),
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final a in plano.atalhos)
                      ActionChip(
                        label: Text('${a.d} · ${a.p} g', style: const TextStyle(fontSize: 13)),
                        onPressed: () => _add(a.d, a.p, agoraHM()),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ),
        Cartao(
          children: [
            const Titulo('Hoje'),
            if (ms.isEmpty) const Pequeno('Nada registrado ainda. Comece pelo café: pão de queijo + 2 ovos cozidos dá uns 16 g.', muted: true),
            for (final m in ms)
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${m.hora} ',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: m.desc),
                        ],
                      ),
                    ),
                  ),
                  Text('${m.prot} g'),
                  IconButton(
                    tooltip: 'Apagar',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => s.alterar(k, (x) => x.refeicoes.removeWhere((r) => r.id == m.id)),
                  ),
                ],
              ),
          ],
        ),
        Cartao(
          children: [
            const Titulo('Cardápio do plano'),
            for (final item in plano.cardapio)
              LinhaEntre(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item[0], style: const TextStyle(fontWeight: FontWeight.w700)),
                    Pequeno(item[1]),
                  ],
                ),
                Pequeno(item[2]),
              ),
            const Pequeno('Valores de proteína são aproximados. Base barata: ovos, frango, arroz, banana, cenoura.', muted: true),
          ],
        ),
        Cartao(
          children: [
            const Titulo('Últimos 7 dias'),
            Barras7(k: k, valor: (dk) => protDia(s.dias, dk).toDouble(), meta: plano.protMin.toDouble()),
          ],
        ),
      ],
    );
  }
}
