import 'package:material_ui/material_ui.dart';

import '../data/plano.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';
import 'checkin.dart';

class TelaHoje extends StatelessWidget {
  final Diario s;
  final String k;
  final void Function(int aba) irPara;
  const TelaHoje({super.key, required this.s, required this.k, required this.irPara});

  @override
  Widget build(BuildContext context) {
    final dias = s.dias, d = s.dia(k), tipo = tipoDo(dias, k), p = d.proteina, peso = ultimoPeso(dias), dow = diaSemana(k);
    final treino = isMusc(tipo) ? plano.treinos[tipo] : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Blocos([
          Bloco('$p g', 'proteína · meta ${plano.protMin}–${plano.protMax}', barra: p / plano.protMin, onTap: () => irPara(1)),
          Bloco(fmtH(d.sonoHoras), 'sono da noite passada', onTap: () => irPara(2)),
          Bloco(peso != null ? '${fmtKg(peso.$2)} kg' : '—', peso != null ? 'peso em ${fmtData(peso.$1)}' : 'peso em jejum', onTap: () => irPara(2)),
        ]),
        if (dow == 1 && d.pesoKg == null) _PesoRapido(s: s, k: k),
        ?_fotos(context),
        if (dow == 0) CartaoCheckin(s: s, dom: k),
        Cartao(
          children: [
            LinhaEntre(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Sobre('Treino de hoje'),
                  Titulo(plano.tipoNome[tipo]!, size: 24),
                  if (treino != null) Pequeno('${treino.sub} · ${rirTexto(k)}', muted: true),
                ],
              ),
              _status(d),
            ),
            DropdownButtonFormField<String>(
              initialValue: tipo,
              decoration: const InputDecoration(labelText: 'Trocar o treino de hoje'),
              items: [
                for (final t in ['A', 'B', 'C', 'cardio', 'descanso'])
                  DropdownMenuItem(value: t, child: Text('${plano.tipoNome[t]}${plano.semanaPadrao[dow] == t ? ' (padrão do dia)' : ''}')),
              ],
              onChanged: (v) => s.alterar(k, (x) => x.tipo = v),
            ),
            ?_acoes(context, d, tipo),
          ],
        ),
        if (treino != null) ...[
          for (final ex in treino.ex) _CartaoExercicio(s: s, k: k, ex: ex),
          Wrap(
            children: [
              const Pequeno('Antes de começar: 5 min de bicicleta e 1 ou 2 séries leves dos dois primeiros exercícios. ', muted: true),
              Link('Abrir o guia de exercícios', plano.guia),
            ],
          ),
        ] else if (tipo == 'cardio')
          ..._cardio(context, d)
        else
          Cartao(
            children: [
              const Titulo('Dia de descanso'),
              Text('O músculo cresce na recuperação. Caminhar leve está liberado. Capriche na proteína e durma às ${plano.sonoDeitar}.'),
            ],
          ),
        if (d.status == 'feito') Cartao(children: [const Titulo('Resumo do treino'), Pequeno(resumoTreino(dias, k))]),
      ],
    );
  }

  Widget _status(Dia d) => switch (d.status) {
    'feito' => Pill('feito${d.fim != null ? ' ${d.fim}' : ''}', tom: TomPill.ok),
    'comecou' => const Pill('em andamento'),
    'pulou' => const Pill('não treinou', tom: TomPill.warn),
    _ => const Pill('pendente'),
  };

  Widget? _fotos(BuildContext context) {
    final prox = fotoDatas(k).where((f) => f.compareTo(addDays(k, -6)) >= 0).firstOrNull;
    if (prox == null || prox.compareTo(k) > 0 || s.dia(prox).fotos || s.dia(k).fotos) return null;
    return Cartao(
      children: [
        LinhaEntre(const Titulo('Dia de fotos'), Pill(prox == k ? 'hoje' : 'desde ${fmtData(prox)}', tom: TomPill.warn)),
        const Pequeno(
          'Frente, lado e costas, mesma luz, mesmo lugar, de manhã em jejum. As fotos ficam no seu celular; aqui você só marca que tirou.',
        ),
        FilledButton(onPressed: () => s.alterar(prox, (x) => x.fotos = true), child: const Text('Tirei as fotos')),
      ],
    );
  }

  Widget? _acoes(BuildContext context, Dia d, String tipo) {
    if (tipo == 'descanso') return null;
    if (d.status == 'feito') {
      return Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton(
          onPressed: () => s.alterar(
            k,
            (x) => x
              ..status = 'comecou'
              ..fim = null,
          ),
          child: const Text('Reabrir treino'),
        ),
      );
    }
    if (d.status == 'comecou') {
      return Row(
        children: [
          Expanded(
            child: FilledButton(
              onPressed: () => s.alterar(
                k,
                (x) => x
                  ..status = 'feito'
                  ..fim = agoraHM(),
              ),
              child: const Text('Feito'),
            ),
          ),
          const SizedBox(width: 10),
          Pequeno('Começou às ${d.inicio ?? ''}', muted: true),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => s.alterar(
                  k,
                  (x) => x
                    ..tipo = tipo
                    ..status = 'comecou'
                    ..inicio = agoraHM(),
                ),
                child: const Text('Vou começar'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => s.alterar(
                k,
                (x) => x
                  ..tipo = tipo
                  ..status = 'pulou',
              ),
              child: const Text('Hoje não deu'),
            ),
          ],
        ),
        if (d.status == 'pulou') const Pequeno('Marcado como não treinou. Sem culpa: amanhã segue o plano.', muted: true),
      ],
    );
  }

  List<Widget> _cardio(BuildContext context, Dia d) => [
    Cartao(
      children: [
        const Titulo('Cardio leve'),
        const Pequeno('20 a 30 minutos num ritmo em que dá para conversar. Esteira inclinada caminhando, bicicleta ou elíptico.'),
        Row(
          children: [
            Expanded(
              child: CampoSalva(
                rotulo: 'Minutos',
                dica: '25',
                teclado: TextInputType.number,
                valor: d.cardioMin != null ? fmtKg(d.cardioMin) : '',
                onSalvar: (v) => s.alterar(
                  k,
                  (x) => x
                    ..cardioMin = num_(v)
                    ..tipo = x.tipo ?? 'cardio',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: d.cardioAp ?? '',
                decoration: const InputDecoration(labelText: 'Aparelho'),
                items: [
                  for (final o in ['', 'Esteira', 'Bicicleta', 'Elíptico', 'Caminhada na rua', 'Outro']) DropdownMenuItem(value: o, child: Text(o)),
                ],
                onChanged: (v) => s.alterar(k, (x) => x.cardioAp = v),
              ),
            ),
          ],
        ),
      ],
    ),
    Cartao(
      children: [
        LinhaEntre(const Titulo('Alongamento 10 min'), d.along ? const Pill('feito', tom: TomPill.ok) : const SizedBox()),
        const ParPoses('quadStretch', 'Frente da coxa · 30 s', 'hamStretch', 'Trás da coxa · 30 s'),
        const Pequeno('Segure cada posição 30 segundos de cada lado, sem balançar. Inclua peito e ombros na parede.'),
        d.along
            ? OutlinedButton(onPressed: () => s.alterar(k, (x) => x.along = false), child: const Text('Desmarcar alongamento'))
            : FilledButton(
                onPressed: () => s.alterar(k, (x) {
                  x.along = true;
                  if (x.status == null) {
                    x
                      ..status = 'comecou'
                      ..inicio = agoraHM()
                      ..tipo = 'cardio';
                  }
                }),
                child: const Text('Fiz o alongamento'),
              ),
      ],
    ),
  ];
}

class _PesoRapido extends StatefulWidget {
  final Diario s;
  final String k;
  const _PesoRapido({required this.s, required this.k});
  @override
  State<_PesoRapido> createState() => _PesoRapidoState();
}

class _PesoRapidoState extends State<_PesoRapido> {
  final _c = TextEditingController();
  @override
  Widget build(BuildContext context) => Cartao(
    children: [
      const LinhaEntre(Titulo('Peso de segunda'), Pill('em jejum')),
      const Pequeno('Ao acordar, depois do banheiro, antes de comer ou beber.', muted: true),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _c,
              keyboardType: tecladoDecimal,
              decoration: const InputDecoration(hintText: 'Ex.: 79,4'),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () {
              final n = num_(_c.text);
              if (n != null && n > 40 && n < 200) {
                widget.s.alterar(
                  widget.k,
                  (x) => x
                    ..pesoKg = n
                    ..pesoJejum = true,
                );
              }
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    ],
  );
}

class _CartaoExercicio extends StatelessWidget {
  final Diario s;
  final String k;
  final Exercicio ex;
  const _CartaoExercicio({required this.s, required this.k, required this.ex});

  @override
  Widget build(BuildContext context) {
    final c = context.cores, dias = s.dias;
    final v = variante(dias, ex, k), d = s.dia(k), sets = d.ex[v.id] ?? [];
    final n = nSeries(ex.s, k), r = v.r ?? ex.r, poses = v.poses ?? ex.poses, tec = v.tec ?? ex.tec;
    final uv = ultimaVez(dias, v.id, k), sg = sugestao(ex, v, uv, k);
    final double? defKg = uv != null ? uv.sets.whereType<Serie>().where((x) => x.kg != null).lastOrNull?.kg : v.ref;
    final total = n > sets.length ? n : sets.length;

    void mexe(int i, void Function(Serie s, Dia d) fn) => s.alterar(k, (x) {
      final a = x.ex[v.id] ??= [];
      while (a.length <= i) {
        a.add(null);
      }
      fn(a[i] ??= Serie(), x);
    });

    return Cartao(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 8,
          children: [
            Titulo(v.nome),
            Text(
              '$n × ${r[0]}–${r[1]}${v.tempo ? ' s' : ''}',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: c.accent),
            ),
          ],
        ),
        if (ex.v.length > 1)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final x in ex.v)
                ChoiceChip(
                  label: Text(x.nome, style: const TextStyle(fontSize: 13)),
                  selected: x.id == v.id,
                  onSelected: (_) => s.alterar(k, (dd) => dd.variante[ex.k] = x.id),
                ),
            ],
          ),
        ParPoses(poses[0], 'Início', poses[1], poses[1] == 'plankBad' ? 'Errado: quadril caído' : 'Fim'),
        Pequeno('$tec Descanso ${ex.d}.'),
        if (ex.guia != null) Link('Ver no guia', '${plano.guia}#${ex.guia}'),
        if (uv != null) Pequeno('Última vez (${fmtData(uv.k)}): ${fmtSets(uv.sets, tempo: v.tempo)}', muted: true),
        if (sg.isNotEmpty) Nota(sg),
        _linhaSerie(context, [const Text('#'), Text(v.tempo ? '—' : 'kg'), Text(v.tempo ? 'segundos' : 'reps'), const Text('ok')], cabecalho: true),
        for (var i = 0; i < total; i++) _serie(context, i, i < sets.length ? sets[i] : null, v, r, defKg, mexe),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: Text(
            'Anotação',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.accent),
          ),
          children: [
            CampoSalva(
              valor: d.notas[v.id] ?? '',
              dica: 'Ex.: máquina ocupada, troquei por…',
              onSalvar: (t) => s.alterar(k, (x) => x.notas[v.id] = t.length > 300 ? t.substring(0, 300) : t),
            ),
          ],
        ),
      ],
    );
  }

  Widget _linhaSerie(BuildContext context, List<Widget> cols, {bool cabecalho = false}) {
    final st = TextStyle(fontSize: 11, letterSpacing: .6, color: context.cores.muted);
    Widget cel(Widget w) => cabecalho
        ? DefaultTextStyle(
            style: st,
            textAlign: TextAlign.center,
            child: Center(child: w),
          )
        : w;
    return Row(
      spacing: 6,
      children: [
        SizedBox(width: 28, child: cel(cols[0])),
        Expanded(child: cel(cols[1])),
        Expanded(child: cel(cols[2])),
        SizedBox(width: 48, child: cel(cols[3])),
      ],
    );
  }

  Widget _serie(BuildContext context, int i, Serie? sr, Variante v, List<int> r, double? defKg, void Function(int, void Function(Serie, Dia)) mexe) {
    final c = context.cores, ok = sr?.ok ?? false;
    return _linhaSerie(context, [
      Text(
        '${i + 1}',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, color: c.muted),
      ),
      v.tempo
          ? Text(
              'corpo',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.muted),
            )
          : CampoSalva(
              centro: true,
              teclado: tecladoDecimal,
              valor: sr?.kg != null ? fmtKg(sr!.kg) : '',
              dica: defKg != null ? fmtKg(defKg) : 'kg',
              onSalvar: (t) => mexe(i, (se, _) => se.kg = num_(t)),
            ),
      CampoSalva(
        centro: true,
        teclado: TextInputType.number,
        valor: sr?.reps?.toString() ?? '',
        dica: '${r[0]}–${r[1]}',
        onSalvar: (t) => mexe(i, (se, _) => se.reps = num_(t)?.round()),
      ),
      SizedBox(
        height: 46,
        child: ok
            ? FilledButton(
                style: FilledButton.styleFrom(backgroundColor: c.ok, padding: EdgeInsets.zero),
                onPressed: () => mexe(i, (se, _) => se.ok = false),
                child: const Icon(Icons.check),
              )
            : OutlinedButton(
                style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => mexe(i, (se, d) {
                  if (se.kg == null && defKg != null) se.kg = defKg;
                  se.ok = true;
                  if (d.status == null || d.status == 'pulou') {
                    d
                      ..status = 'comecou'
                      ..inicio = d.inicio ?? agoraHM()
                      ..tipo = tipoDo(s.dias, k);
                  }
                }),
                child: const Icon(Icons.check),
              ),
      ),
    ]);
  }
}
