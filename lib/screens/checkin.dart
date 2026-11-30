import 'package:material_ui/material_ui.dart';

import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';

class CartaoCheckin extends StatelessWidget {
  final Diario s;
  final String dom;
  const CartaoCheckin({super.key, required this.s, required this.dom});

  @override
  Widget build(BuildContext context) {
    final c = s.dia(dom).checkin ?? Checkin(), r = semanaResumo(s.dias, dom);
    void set(void Function(Checkin c) fn) => s.alterar(dom, (x) => fn(x.checkin ??= Checkin()));
    return Cartao(
      children: [
        LinhaEntre(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [const Sobre('Check-in semanal'), Titulo('Semana de ${fmtData(r.de)} a ${fmtData(r.ate)}')],
          ),
          c.salvo != null ? const Pill('salvo', tom: TomPill.ok) : const SizedBox(),
        ),
        Linha3([
          Metrica(icone: Icons.fitness_center_rounded, valor: '${r.mus}/3', rotulo: 'musculação'),
          Metrica(icone: Icons.favorite_border_rounded, valor: '${r.car}/3', rotulo: 'cardio'),
          Metrica(icone: Icons.bedtime_outlined, valor: r.sono != null ? fmtH(r.sono) : '—', rotulo: 'sono médio'),
        ]),
        Pequeno(
          'Proteína média: ${r.prot != null ? '${r.prot!.round()} g' : '—'} em ${r.protDias} dias registrados. Peso: ${r.pesos.isNotEmpty ? r.pesos.join(', ') : 'não registrado'}.',
        ),
        Pequeno('Disposição na semana (1 = péssima, 5 = ótima)', muted: true),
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
          decoration: const InputDecoration(labelText: 'Dor'),
          items: const [
            DropdownMenuItem(value: '', child: Text('Escolha')),
            DropdownMenuItem(value: 'nenhuma', child: Text('Nenhuma')),
            DropdownMenuItem(value: 'muscular', child: Text('Só dor muscular (1–3 dias depois do treino)')),
            DropdownMenuItem(value: 'articular', child: Text('Dor em articulação (joelho, ombro, lombar…)')),
            DropdownMenuItem(value: 'outra', child: Text('Outra')),
          ],
          onChanged: (v) => set((x) => x.dor = v),
        ),
        if (c.dor == 'articular')
          const Nota(
            'Dor em articulação: não force o movimento que dói. Se durar mais de uma semana, ou piorar, procure um fisioterapeuta ou médico.',
            aviso: true,
          ),
        CampoSalva(
          rotulo: 'Observações',
          linhas: 3,
          valor: c.obs ?? '',
          dica: 'Como foi a semana, o que atrapalhou, o que quer mudar',
          onSalvar: (t) => set((x) => x.obs = t),
        ),
        FilledButton(onPressed: () => set((x) => x.salvo = DateTime.now().toIso8601String()), child: const Text('Salvar check-in')),
        if (c.analise != null) Nota(c.analise!, icone: Icons.auto_awesome_outlined),
      ],
    );
  }
}
