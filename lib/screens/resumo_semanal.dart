import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/agua.dart';
import '../logic/regras.dart';
import '../logic/resumo_semanal.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';
import '../l10n/tr.dart';

/// Resumo da semana (segunda a domingo): treinos, proteína, sono, água, peso e recordes.
/// Dá para voltar para semanas anteriores. Base do check-in de domingo.
class TelaResumoSemanal extends StatefulWidget {
  final Diario s;

  /// Domingo da semana mostrada ao abrir.
  final String domingo;
  const TelaResumoSemanal({super.key, required this.s, required this.domingo});

  @override
  State<TelaResumoSemanal> createState() => _TelaResumoSemanalState();
}

class _TelaResumoSemanalState extends State<TelaResumoSemanal> {
  late String _dom = widget.domingo;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.s,
    builder: (context, _) {
      final s = widget.s, c = context.cores, r = resumoSemanal(s.dias, _dom);
      final atual = domingoDaSemana(hoje()), podeAvancar = _dom.compareTo(atual) < 0;
      return Scaffold(
        appBar: AppBar(
          title: Text(tr('Resumo da semana'), style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              tooltip: tr('Copiar resumo'),
              icon: const Icon(Icons.copy_rounded),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: resumoSemanalTexto(r, nomeVariante)));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Resumo copiado. Cole no chat do coach.'))));
                }
              },
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: espacar([
            Row(
              children: [
                IconButton(
                  tooltip: tr('Semana anterior'),
                  onPressed: () => setState(() => _dom = addDays(_dom, -7)),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Titulo('${fmtData(r.de)} a ${fmtData(r.ate)}', size: 18),
                      Pequeno(
                        _dom == atual
                            ? tr('Semana atual · semana {0} do ciclo', [semanaCiclo(r.de).clamp(1, 99)])
                            : tr('Semana {0} do ciclo', [semanaCiclo(r.de).clamp(1, 99)]),
                        muted: true,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('Próxima semana'),
                  onPressed: podeAvancar ? () => setState(() => _dom = addDays(_dom, 7)) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            if (r.vazio) Nota(tr('Nada registrado nesta semana ainda. Os números aparecem conforme você anota treino, comida, sono, água e peso.')),
            _treinos(c, r),
            Linha3([
              Metrica(
                icone: Icons.egg_alt_outlined,
                valor: r.protMedia != null ? '${r.protMedia!.round()} g' : '—',
                rotulo: tr('proteína média'),
                progresso: r.protMedia != null ? r.protMedia! / r.protMeta : null,
              ),
              Metrica(
                icone: Icons.bedtime_outlined,
                valor: fmtH(r.sonoMedia),
                rotulo: tr('sono médio'),
                progresso: r.sonoMedia != null ? r.sonoMedia! / 8 : null,
              ),
              Metrica(icone: Icons.water_drop_outlined, valor: r.aguaMedia != null ? fmtLitros(r.aguaMedia!) : '—', rotulo: tr('água por dia')),
            ]),
            Cartao(
              children: [
                Sobre(tr('Proteína por dia')),
                Pequeno(
                  r.protDias == 0
                      ? tr('Nenhuma refeição registrada.')
                      : tr('Meta de {0} g batida em {1} de {2} dias registrados.', [r.protMeta, r.protNaMeta, r.protDias]),
                  muted: true,
                ),
                Barras7(k: r.ate, valor: (dk) => s.dia(dk).proteina > 0 ? s.dia(dk).proteina.toDouble() : null, meta: r.protMeta.toDouble()),
              ],
            ),
            Cartao(
              children: [
                Sobre(tr('Sono por noite')),
                Pequeno(r.sonoDias == 0 ? tr('Nenhuma noite registrada.') : tr('{0} de {1} noites com 7 h ou mais.', [r.sono7h, r.sonoDias]), muted: true),
                Barras7(k: r.ate, valor: (dk) => s.dia(dk).sonoHoras, meta: 8, horas: true),
              ],
            ),
            Cartao(
              children: [
                Row(
                  children: [
                    const IconeQuadro(Icons.water_drop_outlined, tam: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Titulo(tr('Água'), size: 16),
                          Pequeno(
                            r.aguaDias == 0
                                ? tr('Nenhum copo registrado.')
                                : tr('Meta do dia batida em {0} de {1} dias registrados.', [r.aguaNaMeta, r.aguaDias]),
                            muted: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            _peso(c, r),
            _recordes(c, r),
            if (!r.vazio)
              Cartao(
                children: [
                  Sobre(tr('Destaques')),
                  for (final t in destaques(r))
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(Icons.chevron_right_rounded, size: 18, color: c.accentDeep),
                        ),
                        const SizedBox(width: 4),
                        Expanded(child: Pequeno(t)),
                      ],
                    ),
                ],
              ),
          ], 14),
        ),
      );
    },
  );

  Widget _treinos(Cores c, ResumoSemanal r) => Cartao(
    children: [
      Sobre(tr('Treinos')),
      Row(
        children: [
          Expanded(child: _contador(c, Icons.fitness_center_rounded, r.musFeitos, r.musMeta, tr('musculação'))),
          Expanded(child: _contador(c, Icons.favorite_border_rounded, r.carFeitos, r.carMeta, tr('cardio'))),
        ],
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final x in r.diasSemana)
            Column(
              children: [
                Text(
                  dias[diaSemana(x)].substring(0, 3),
                  style: TextStyle(fontSize: 11.5, color: c.muted, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                CircleAvatar(
                  radius: 15,
                  backgroundColor: r.treinosFeitos.containsKey(x) ? c.accent : c.surface2,
                  child: Text(
                    r.treinosFeitos[x] == null ? '' : (isMusc(r.treinosFeitos[x]!) ? siglaTipo(r.treinosFeitos[x]!) : _abrev(r.treinosFeitos[x]!)),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white),
                  ),
                ),
              ],
            ),
        ],
      ),
    ],
  );

  String _abrev(String t) => t == 'cardio' ? '♥' : '✓';

  Widget _contador(Cores c, IconData ic, int v, int meta, String rot) => Row(
    children: [
      IconeQuadro(ic, tam: 40),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$v/$meta', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(
              rot,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _peso(Cores c, ResumoSemanal r) {
    final v = r.variacaoPeso;
    return Cartao(
      children: [
        Row(
          children: [
            const IconeQuadro(Icons.monitor_weight_outlined, tam: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Titulo(r.pesoAtual != null ? '${fmtKg(r.pesoAtual!.$2)} kg' : tr('Sem pesagem'), size: 16),
                  Pequeno(
                    r.pesoAtual == null
                        ? tr('Pese na segunda, em jejum, ao acordar.')
                        : v != null
                        ? tr('{0} desde {1} ({2} kg)', [fmtVariacao(v), fmtData(r.pesoAnterior!.$1), fmtKg(r.pesoAnterior!.$2)])
                        : tr('Primeira pesagem registrada ({0}).', [fmtData(r.pesoAtual!.$1)]),
                    muted: true,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (v != null) Pequeno(tr('O peso oscila 0,5 a 1 kg de um dia para o outro (água, sal, intestino). Olhe a tendência de várias semanas.'), muted: true),
      ],
    );
  }

  Widget _recordes(Cores c, ResumoSemanal r) => Cartao(
    children: [
      Row(
        children: [
          Icon(Icons.emoji_events_rounded, color: c.accentDeep),
          const SizedBox(width: 8),
          Titulo(
            r.recordes.isEmpty ? tr('Recordes') : (r.recordes.length == 1 ? tr('1 recorde na semana') : tr('{0} recordes na semana', [r.recordes.length])),
            size: 16,
          ),
        ],
      ),
      if (r.recordes.isEmpty) Pequeno(tr('Nenhum recorde nesta semana. Eles aparecem quando você sobe carga ou faz mais repetições.'), muted: true),
      for (final (data, rec) in r.recordes)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(nomeVariante(rec.id), style: const TextStyle(fontWeight: FontWeight.w600)),
            Pequeno(
              rec.carga
                  ? tr('{0} kg × {1} em {2} (antes {3} kg × {4})', [
                      fmtKg(rec.hoje.maxKg),
                      rec.hoje.repsNoMax,
                      fmtData(data),
                      fmtKg(rec.antes.maxKg),
                      rec.antes.repsNoMax,
                    ])
                  : tr('Mais repetições em {0}: força estimada {1} kg (antes {2} kg)', [
                      fmtData(data),
                      fmtKg(rec.hoje.forca.round()),
                      fmtKg(rec.antes.forca.round()),
                    ]),
              muted: true,
            ),
          ],
        ),
    ],
  );
}
