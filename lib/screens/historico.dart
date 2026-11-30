import 'package:material_ui/material_ui.dart';

import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';

class TelaHistorico extends StatefulWidget {
  final Diario s;
  final String k;
  const TelaHistorico({super.key, required this.s, required this.k});
  @override
  State<TelaHistorico> createState() => _TelaHistoricoState();
}

class _TelaHistoricoState extends State<TelaHistorico> {
  String _sel = 'leg-press';
  @override
  Widget build(BuildContext context) {
    final dias = widget.s.dias, k = widget.k, vs = plano.variantesComCarga;
    final cur = vs.firstWhere((x) => x.$2.id == _sel, orElse: () => vs.first);
    final pts = <(String, double, List<Serie?>)>[];
    for (final x in dias.keys.toList()..sort()) {
      final st = dias[x]!.ex[cur.$2.id];
      final kgs = st?.whereType<Serie>().where((z) => z.kg != null).map((z) => z.kg!).toList() ?? [];
      if (kgs.isNotEmpty) pts.add((x, kgs.reduce((a, b) => a > b ? a : b), st!));
    }
    final ks = <String>[];
    for (var i = 0; i < 28; i++) {
      final x = addDays(k, -i);
      if (x.compareTo(plano.cicloInicio) < 0) break;
      ks.add(x);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Histórico e evolução', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),

        children: espacar([
          Cartao(
            children: [
              const Titulo('Evolução das cargas'),
              DropdownButtonFormField<String>(
                initialValue: cur.$2.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Exercício'),
                items: [
                  for (final x in vs)
                    DropdownMenuItem(
                      value: x.$2.id,
                      child: Text('${x.$1} · ${x.$2.nome}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _sel = v ?? _sel),
              ),
              if (pts.isEmpty)
                const Pequeno('Ainda sem registro deste exercício.', muted: true)
              else ...[
                if (pts.length > 1) GraficoLinha([for (final p in pts) (p.$1, p.$2, false)], porIndice: true),
                for (final p in pts.reversed) LinhaEntre(Text(fmtData(p.$1)), Pequeno(fmtSets(p.$3))),
              ],
            ],
          ),
          Cartao(children: [const Titulo('Últimos dias'), for (final x in ks) _linha(dias, x, k)]),
        ], 14),
      ),
    );
  }

  Widget _linha(Map<String, Dia> dias, String x, String k) {
    final d = dias[x] ?? Dia(x), t = tipoDo(dias, x);
    final st = switch (d.status) {
      'feito' => const Pill('feito', tom: TomPill.ok),
      'pulou' => const Pill('não treinou', tom: TomPill.warn),
      'comecou' => const Pill('começou'),
      _ => t == 'descanso' ? const Pill('descanso') : (x.compareTo(k) < 0 ? const Pill('sem registro', tom: TomPill.warn) : const Pill('pendente')),
    };
    return LinhaEntre(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${dias_(x)} ${fmtData(x)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ' · ${plano.tipoNome[t]}'),
              ],
            ),
          ),
          Pequeno(
            '${d.proteina > 0 ? '${d.proteina} g proteína' : 'proteína —'} · sono ${fmtH(d.sonoHoras)}${d.pesoKg != null ? ' · ${fmtKg(d.pesoKg)} kg' : ''}${d.obsHist != null ? ' · ${d.obsHist}' : ''}',
            muted: true,
          ),
        ],
      ),
      st,
    );
  }

  String dias_(String x) => dias[diaSemana(x)].substring(0, 3);
}
