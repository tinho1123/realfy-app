import 'package:material_ui/material_ui.dart';

import '../logic/resumo_semanal.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import 'resumo_semanal.dart';
import '../l10n/tr.dart';

class CartaoCheckin extends StatelessWidget {
  final Diario s;
  final String dom;
  const CartaoCheckin({super.key, required this.s, required this.dom});

  @override
  Widget build(BuildContext context) {
    final c = s.dia(dom).checkin ?? Checkin(), r = resumoSemanal(s.dias, dom);
    void set(void Function(Checkin c) fn) => s.alterar(dom, (x) => fn(x.checkin ??= Checkin()));
    return Cartao(
      children: [
        LinhaEntre(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Sobre(tr('Check-in semanal')),
              Titulo(tr('Semana de {0} a {1}', [fmtData(r.de), fmtData(r.ate)])),
            ],
          ),
          c.salvo != null ? Pill(tr('salvo'), tom: TomPill.ok) : const SizedBox(),
        ),
        Linha3([
          Metrica(icone: Icons.fitness_center_rounded, valor: '${r.musFeitos}/${r.musMeta}', rotulo: tr('musculação')),
          Metrica(icone: Icons.favorite_border_rounded, valor: '${r.carFeitos}/${r.carMeta}', rotulo: tr('cardio')),
          Metrica(icone: Icons.bedtime_outlined, valor: fmtH(r.sonoMedia), rotulo: tr('sono médio')),
        ]),
        Pequeno(
          tr('Proteína média: {0} em {1} dias registrados. Peso: {2}.', [
            r.protMedia != null ? '${r.protMedia!.round()} g' : '—',
            r.protDias,
            r.pesoAtual != null ? '${fmtKg(r.pesoAtual!.$2)} kg${r.variacaoPeso != null ? ' (${fmtVariacao(r.variacaoPeso!)})' : ''}' : tr('não registrado'),
          ]),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TelaResumoSemanal(s: s, domingo: dom),
            ),
          ),
          icon: const Icon(Icons.insights_rounded),
          label: Text(tr('Ver resumo completo da semana')),
        ),
        Pequeno(tr('Disposição na semana (1 = péssima, 5 = ótima)'), muted: true),
        Row(
          spacing: 6,
          children: [
            for (var n = 1; n <= 5; n++)
              Expanded(
                child: c.disp == n
                    ? FilledButton(
                        onPressed: () => set((x) => x.disp = n),
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$n'),
                      )
                    : OutlinedButton(
                        onPressed: () => set((x) => x.disp = n),
                        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text('$n'),
                      ),
              ),
          ],
        ),
        DropdownButtonFormField<String>(
          initialValue: c.dor ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('Dor')),
          items: [
            DropdownMenuItem(value: '', child: Text(tr('Escolha'))),
            DropdownMenuItem(value: 'nenhuma', child: Text(tr('Nenhuma'))),
            DropdownMenuItem(value: 'muscular', child: Text(tr('Só dor muscular (1–3 dias depois do treino)'))),
            DropdownMenuItem(value: 'articular', child: Text(tr('Dor em articulação (joelho, ombro, lombar…)'))),
            DropdownMenuItem(value: 'outra', child: Text(tr('Outra'))),
          ],
          onChanged: (v) => set((x) => x.dor = v),
        ),
        if (c.dor == 'articular')
          Nota(
            tr('Dor em articulação: não force o movimento que dói. Se durar mais de uma semana, ou piorar, procure um fisioterapeuta ou médico.'),
            aviso: true,
          ),
        CampoSalva(
          rotulo: tr('Observações'),
          linhas: 3,
          valor: c.obs ?? '',
          dica: tr('Como foi a semana, o que atrapalhou, o que quer mudar'),
          onSalvar: (t) => set((x) => x.obs = t),
        ),
        FilledButton(onPressed: () => set((x) => x.salvo = DateTime.now().toIso8601String()), child: Text(tr('Salvar check-in'))),
        if (c.analise != null) Nota(c.analise!, icone: Icons.auto_awesome_outlined),
      ],
    );
  }
}
