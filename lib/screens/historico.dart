import 'package:material_ui/material_ui.dart';

import '../data/plano.dart';
import '../logic/recordes.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../l10n/tr.dart';

class TelaHistorico extends StatefulWidget {
  final Diario s;
  final String k;
  const TelaHistorico({super.key, required this.s, required this.k});
  @override
  State<TelaHistorico> createState() => _TelaHistoricoState();
}

enum _Metrica { carga, forca, volume }

class _TelaHistoricoState extends State<TelaHistorico> {
  String? _sel;
  _Metrica _m = _Metrica.carga;

  @override
  Widget build(BuildContext context) {
    final dias = widget.s.dias, k = widget.k, vs = plano.variantesComCarga;
    final hist = {for (final x in vs) x.$2.id: sessoesDe(dias, x.$2.id, ate: k)};
    // Começa no exercício treinado mais recentemente.
    final comDado = vs.where((x) => hist[x.$2.id]!.isNotEmpty).toList()..sort((a, b) => hist[b.$2.id]!.last.data.compareTo(hist[a.$2.id]!.last.data));
    final sel = _sel ?? (comDado.isNotEmpty ? comDado.first.$2.id : vs.first.$2.id);
    final cur = vs.firstWhere((x) => x.$2.id == sel, orElse: () => vs.first);
    final ss = hist[cur.$2.id]!;
    final rec = recordesDe(ss);
    double valor(SessaoEx x) => switch (_m) {
      _Metrica.carga => x.maxKg,
      _Metrica.forca => double.parse(x.forca.toStringAsFixed(1)),
      _Metrica.volume => x.volume,
    };
    final ks = <String>[];
    for (var i = 0; i < 28; i++) {
      final x = addDays(k, -i);
      if (x.compareTo(cicloInicio) < 0) break;
      ks.add(x);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Histórico e evolução'), style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: espacar([
          Cartao(
            children: [
              Titulo(tr('Evolução das cargas')),
              DropdownButtonFormField<String>(
                key: ValueKey(cur.$2.id),
                initialValue: cur.$2.id,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('Exercício')),
                items: [
                  for (final x in [...comDado, ...vs.where((v) => !comDado.contains(v))])
                    DropdownMenuItem(
                      value: x.$2.id,
                      child: Text('${x.$1} · ${x.$2.nome}${hist[x.$2.id]!.isEmpty ? tr(' (sem registro)') : ''}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => setState(() => _sel = v ?? _sel),
              ),
              if (rec == null)
                Pequeno(tr('Ainda sem registro deste exercício. As séries contam quando você marca como feitas.'), muted: true)
              else ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Pill(tr('recorde {0} kg × {1}', [fmtKg(rec.carga.maxKg), rec.carga.repsNoMax]), tom: TomPill.ok, icone: Icons.emoji_events_outlined),
                    if (ss.length >= 2) Pill(_variacao(rec)),
                  ],
                ),
                Segmentos<_Metrica>(
                  opcoes: [(_Metrica.carga, tr('Carga')), (_Metrica.forca, tr('Força est.')), (_Metrica.volume, tr('Volume'))],
                  valor: _m,
                  onChanged: (v) => setState(() => _m = v),
                ),
                if (ss.length > 1)
                  GraficoLinha([for (final x in ss) (x.data, valor(x), false)], porIndice: true)
                else
                  Pequeno(tr('O gráfico aparece a partir do segundo treino deste exercício.'), muted: true),
                Pequeno(switch (_m) {
                  _Metrica.carga => tr('Maior carga usada em cada treino.'),
                  _Metrica.forca => tr(
                    'Quanto você levantaria em 1 repetição, estimado pelas suas séries. Sobe quando você faz mais repetições com o mesmo peso.',
                  ),
                  _Metrica.volume => tr('Carga × repetições somadas no treino, em kg.'),
                }, muted: true),
                for (final x in ss.reversed.take(8)) LinhaEntre(Text(fmtData(x.data)), Pequeno(fmtSets(x.series))),
              ],
            ],
          ),
          if (comDado.isNotEmpty) _cartaoRecordes(hist, comDado, k),
          Cartao(children: [Titulo(tr('Últimos dias')), for (final x in ks) _linha(dias, x, k)]),
        ], 14),
      ),
    );
  }

  String _variacao(Recordes r) {
    final dif = r.ultima.maxKg - r.primeira.maxKg;
    if (dif == 0) return tr('mesma carga desde {0}', [fmtData(r.primeira.data)]);
    return tr('{0}{1} kg desde {2}', [dif > 0 ? '+' : '', fmtKg(double.parse(dif.toStringAsFixed(1))), fmtData(r.primeira.data)]);
  }

  Widget _cartaoRecordes(Map<String, List<SessaoEx>> hist, List<(String, Variante)> comDado, String k) {
    final semana = addDays(k, -6);
    return Cartao(
      children: [
        Titulo(tr('Seus recordes')),
        Pequeno(tr('Maior carga em cada exercício. Mesmo peso com mais repetições também conta.'), muted: true),
        for (final x in comDado)
          Builder(
            builder: (_) {
              final r = recordesDe(hist[x.$2.id]!)!;
              final novo = r.sessoes > 1 && r.carga.data.compareTo(semana) >= 0 && r.carga != r.primeira;
              return InkWell(
                onTap: () => setState(() => _sel = x.$2.id),
                child: LinhaEntre(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(x.$2.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Pequeno(tr('em {0} · {1} {2}', [fmtData(r.carga.data), r.sessoes, r.sessoes == 1 ? tr('treino') : tr('treinos')]), muted: true),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (novo) ...[Pill(tr('novo'), tom: TomPill.ok), const SizedBox(width: 6)],
                      Text(tr('{0} kg × {1}', [fmtKg(r.carga.maxKg), r.carga.repsNoMax]), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _linha(Map<String, Dia> dias, String x, String k) {
    final d = dias[x] ?? Dia(x), t = tipoDo(dias, x);
    final st = switch (d.status) {
      'feito' => Pill(tr('feito'), tom: TomPill.ok),
      'pulou' => Pill(tr('não treinou'), tom: TomPill.warn),
      'comecou' => Pill(tr('começou')),
      _ => t == 'descanso' ? Pill(tr('descanso')) : (x.compareTo(k) < 0 ? Pill(tr('sem registro'), tom: TomPill.warn) : Pill(tr('pendente'))),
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
                TextSpan(text: ' · ${nomeTipo(t)}'),
              ],
            ),
          ),
          Pequeno(
            tr('{0} · sono {1}{2}{3}', [
              d.proteina > 0 ? tr('{0} g proteína', [d.proteina]) : tr('proteína —'),
              fmtH(d.sonoHoras),
              d.pesoKg != null ? tr(' · {0} kg', [fmtKg(d.pesoKg)]) : '',
              d.obsHist != null ? ' · ${d.obsHist}' : '',
            ]),
            muted: true,
          ),
        ],
      ),
      st,
    );
  }

  String dias_(String x) => dias[diaSemana(x)].substring(0, 3);
}
