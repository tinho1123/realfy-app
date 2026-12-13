import 'package:material_ui/material_ui.dart';

import '../logic/regras.dart';
import '../logic/resumo_semanal.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';
import 'checkin.dart';
import 'fotos.dart';
import 'historico.dart';
import 'medidas.dart';
import 'resumo_semanal.dart';
import '../l10n/tr.dart';

/// Aba Progresso: resumo da semana, check-in, peso, medidas, sono, fotos, recordes e histórico.
class TelaProgresso extends StatelessWidget {
  final Diario s;
  final String k;
  const TelaProgresso({super.key, required this.s, required this.k});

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
    final c = context.cores, d = s.dia(k), dias = s.dias;
    final pts = (dias.keys.toList()..sort()).where((x) => dias[x]!.pesoKg != null).map((x) => (x, dias[x]!.pesoKg!, !dias[x]!.pesoJejum)).toList();
    final jejum = pts.where((p) => !p.$3).toList();
    final variacao = jejum.length >= 2 ? jejum.last.$2 - jejum.first.$2 : null;
    final segunda = diaSemana(k) == 1;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      children: espacar([
        Titulo(tr('Progresso'), size: 30),
        Pequeno(tr('Como você está evoluindo'), muted: true),
        Secao(tr('Esta semana')),
        _link(
          context,
          c,
          Icons.insights_rounded,
          tr('Resumo da semana'),
          tr('Treinos, proteína, sono e água de segunda a domingo'),
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TelaResumoSemanal(s: s, domingo: domingoDaSemana(k)),
            ),
          ),
        ),
        // No domingo o check-in vem logo no topo; nos outros dias fica no fim.
        if (diaSemana(k) == 0) CartaoCheckin(s: s, dom: k),
        Secao(tr('Corpo')),
        // Peso
        Cartao(
          children: [
            Row(
              children: [
                const IconeQuadro(Icons.monitor_weight_outlined),
                const SizedBox(width: 12),
                Expanded(child: Titulo(tr('Peso'), size: 18)),
                Pill(segunda ? tr('hoje é dia de pesar') : tr('pesagem às segundas'), tom: segunda && d.pesoKg == null ? TomPill.warn : TomPill.normal),
              ],
            ),
            if (pts.isNotEmpty)
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(fmtKg(pts.last.$2), style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, height: 1)),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      'kg',
                      style: TextStyle(color: c.muted, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const Spacer(),
                  if (variacao != null)
                    Pill(
                      tr('{0}{1} kg desde {2}', [variacao > 0 ? '+' : '', fmtKg(double.parse(variacao.toStringAsFixed(1))), fmtData(jejum.first.$1)]),
                      tom: TomPill.ok,
                    ),
                ],
              ),
            CampoSalva(
              rotulo: segunda ? tr('Peso de hoje, em jejum') : tr('Peso de hoje'),
              dica: tr('Ex.: 79,4'),
              sufixo: 'kg',
              teclado: tecladoDecimal,
              valor: d.pesoKg != null ? fmtKg(d.pesoKg) : '',
              onSalvar: (t) {
                final kg = num_(t);
                s.alterar(k, (x) {
                  if (kg != null && kg > 40 && kg < 200) {
                    x.pesoKg = kg;
                  } else if (kg == null) {
                    x.pesoKg = null;
                  }
                });
              },
            ),
            Segmentos<bool>(
              opcoes: [(true, tr('Em jejum')), (false, tr('Depois de comer'))],
              valor: d.pesoJejum,
              onChanged: (v) => s.alterar(k, (x) => x.pesoJejum = v),
            ),
            if (pts.length >= 2) GraficoLinha(pts),
            Pequeno(
              pts.length >= 2
                  ? tr('Ponto cheio = em jejum. Compare só pesagens em jejum: 1 kg de um dia para o outro é água, não gordura.')
                  : tr('Pese às segundas, ao acordar, depois do banheiro e antes de comer. O gráfico aparece a partir da segunda pesagem.'),
              muted: true,
            ),
          ],
        ),
        CartaoMedidas(s: s, k: k),
        // Sono
        Cartao(
          children: [
            Row(
              children: [
                const IconeQuadro(Icons.bedtime_outlined),
                const SizedBox(width: 12),
                Expanded(child: Titulo(tr('Sono'), size: 18)),
                Pill(tr('meta {0}–{1}', [plano.sonoDeitar, plano.sonoAcordar])),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: _horaBotao(
                    context,
                    c,
                    tr('Deitei'),
                    d.deitou,
                    Icons.nightlight_round,
                    () => _hora(context, d.deitou, (v) => s.alterar(k, (x) => x.deitou = v)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _horaBotao(
                    context,
                    c,
                    tr('Acordei'),
                    d.acordou,
                    Icons.wb_sunny_outlined,
                    () => _hora(context, d.acordou, (v) => s.alterar(k, (x) => x.acordou = v)),
                  ),
                ),
              ],
            ),
            Pequeno(
              d.sonoHoras != null
                  ? tr('Você dormiu {0} esta noite.', [fmtH(d.sonoHoras)])
                  : tr('Preencha ao acordar. Celular longe da cama 30 min antes ajuda a pegar no sono.'),
              muted: true,
            ),
            Barras7(k: k, valor: (dk) => s.dia(dk).sonoHoras, meta: 8, horas: true),
          ],
        ),
        CartaoFotos(s: s, k: k),
        Secao(tr('Treino')),
        _link(
          context,
          c,
          Icons.show_chart_rounded,
          tr('Recordes e histórico'),
          tr('Cargas por exercício, recordes e últimos 28 dias'),
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TelaHistorico(s: s, k: k),
            ),
          ),
        ),
        if (diaSemana(k) != 0) ...[Secao(tr('Check-in de domingo')), CartaoCheckin(s: s, dom: lastSunday(k))],
      ], 16),
    );
  }

  Widget _link(BuildContext context, Cores c, IconData ic, String t, String sub, VoidCallback onTap) => Cartao(
    onTap: onTap,
    children: [
      Row(
        children: [
          IconeQuadro(ic),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Titulo(t, size: 16), Pequeno(sub, muted: true)]),
          ),
          Icon(Icons.chevron_right, color: c.muted),
        ],
      ),
    ],
  );

  Widget _horaBotao(BuildContext context, Cores c, String rot, String? v, IconData ic, VoidCallback onTap) => Material(
    color: c.surface2,
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(ic, color: c.accentDeep, size: 20),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rot,
                    style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w600),
                  ),
                  Text(v ?? '--:--', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
