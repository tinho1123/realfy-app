import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../logic/regras.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import 'checkin.dart';

class TelaCorpo extends StatelessWidget {
  final Diario s;
  final String k;
  const TelaCorpo({super.key, required this.s, required this.k});

  Future<void> _hora(BuildContext context, String? atual, void Function(String) ok) async {
    final ini = hm2min(atual);
    final t = await showTimePicker(
      context: context,
      initialTime: ini != null ? TimeOfDay(hour: ini ~/ 60, minute: ini % 60) : TimeOfDay.now(),
    );
    if (t != null) ok('${pad(t.hour)}:${pad(t.minute)}');
  }

  @override
  Widget build(BuildContext context) {
    final d = s.dia(k), dias = s.dias;
    final pts = (dias.keys.toList()..sort()).where((x) => dias[x]!.pesoKg != null).map((x) => (x, dias[x]!.pesoKg!, !dias[x]!.pesoJejum)).toList();
    final prox = fotoDatas(k).firstWhere((x) => x.compareTo(k) >= 0);
    final feitas = (dias.keys.where((x) => dias[x]!.fotos).toList()..sort());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Cartao(
          children: [
            LinhaEntre(const Titulo('Sono da noite passada'), Pill('meta ${plano.sonoDeitar}–${plano.sonoAcordar}')),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _hora(context, d.deitou, (v) => s.alterar(k, (x) => x.deitou = v)),
                    child: Text('Deitei: ${d.deitou ?? '--:--'}'),
                  ),
                ),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _hora(context, d.acordou, (v) => s.alterar(k, (x) => x.acordou = v)),
                    child: Text('Acordei: ${d.acordou ?? '--:--'}'),
                  ),
                ),
              ],
            ),
            Pequeno(
              '${d.sonoHoras != null ? 'Dormiu ${fmtH(d.sonoHoras)}.' : 'Preencha ao acordar.'} Celular longe da cama 30 min antes ajuda a pegar no sono.',
              muted: true,
            ),
            Barras7(k: k, valor: (dk) => s.dia(dk).sonoHoras, meta: 8, horas: true),
          ],
        ),
        Cartao(
          children: [
            const LinhaEntre(Titulo('Peso'), Pill('segunda, em jejum')),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: CampoSalva(
                    rotulo: 'Peso hoje (kg)',
                    dica: 'Ex.: 79,4',
                    teclado: tecladoDecimal,
                    valor: d.pesoKg != null ? fmtKg(d.pesoKg) : '',
                    onSalvar: (t) {
                      final kg = num_(t);
                      s.alterar(k, (x) => (kg != null && kg > 40 && kg < 200) ? x.pesoKg = kg : (kg == null ? x.pesoKg = null : null));
                    },
                  ),
                ),
                Expanded(
                  child: DropdownButtonFormField<bool>(
                    initialValue: d.pesoJejum,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Como pesou'),
                    items: const [
                      DropdownMenuItem(value: true, child: Text('Em jejum')),
                      DropdownMenuItem(value: false, child: Text('Depois de comer')),
                    ],
                    onChanged: (v) => s.alterar(k, (x) => x.pesoJejum = v ?? true),
                  ),
                ),
              ],
            ),
            if (pts.length >= 2) ...[
              GraficoLinha(pts),
              const Pequeno('Ponto cheio = em jejum; vazio = depois de comer ou vestido.', muted: true),
            ] else
              Pequeno(pts.isNotEmpty ? '1 pesagem registrada. O gráfico aparece a partir da segunda.' : 'Nenhuma pesagem ainda.', muted: true),
            const Pequeno('Compare só pesagens em jejum. Variação de 1 kg de um dia para o outro é água, não gordura.', muted: true),
          ],
        ),
        Cartao(
          children: [
            const LinhaEntre(Titulo('Fotos de evolução'), Pill('a cada 4 semanas')),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Próximas fotos: '),
                  TextSpan(
                    text: fmtDiaLongo(prox),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const Pequeno('Frente, lado e costas; mesma luz, mesmo lugar, de manhã em jejum. Guarde no celular numa pasta só delas.'),
            if (feitas.isNotEmpty) Pequeno('Já tirou em: ${feitas.map(fmtData).join(', ')}.', muted: true),
          ],
        ),
        CartaoCheckin(s: s, dom: lastSunday(k)),
        Cartao(
          children: [
            const Titulo('Seus dados'),
            const Pequeno(
              'Por enquanto tudo fica salvo só neste celular. Quando tiver login, os dados vão para a nuvem. Até lá, faça backup antes de trocar de aparelho.',
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: s.exportar()));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(const SnackBar(content: Text('Backup copiado. Cole num lugar seguro (ex.: e-mail para você).')));
                    }
                  },
                  child: const Text('Copiar backup'),
                ),
                OutlinedButton(onPressed: () => _importar(context), child: const Text('Importar backup')),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _importar(BuildContext context) async {
    final c = TextEditingController();
    final texto = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar backup'),
        content: TextField(
          controller: c,
          maxLines: 8,
          decoration: const InputDecoration(hintText: 'Cole aqui o texto do backup'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Importar')),
        ],
      ),
    );
    if (texto == null || texto.trim().isEmpty || !context.mounted) return;
    String msg;
    try {
      msg = '${s.importar(texto)} dias importados.';
    } catch (_) {
      msg = 'Texto inválido.';
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
