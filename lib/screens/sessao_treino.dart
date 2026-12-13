import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/plano.dart';
import '../logic/prescricao.dart';
import '../servicos/notificacoes.dart';
import '../logic/recordes.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/musculos.dart';
import '../widgets/video_exercicio.dart';
import '../widgets/tema.dart';
import 'treino.dart';
import '../l10n/tr.dart';

/// Quebra a explicação do exercício em passos curtos e numerados.
List<String> passosDe(String tec) {
  final partes = tec.split(RegExp(r'(?<=[.;])\s+|,\s+')).map((p) => p.trim().replaceAll(RegExp(r'[.;]$'), '')).where((p) => p.length > 2).toList();
  return [for (final p in partes) p[0].toUpperCase() + p.substring(1)];
}

int segundosDe(String d) {
  final m = RegExp(r'(\d+)\s*(min|s)').firstMatch(d);
  if (m == null) return 90;
  final n = int.parse(m.group(1)!);
  return m.group(2) == 'min' ? n * 60 : n;
}

/// Treino de musculação passo a passo: um exercício por vez, com descanso cronometrado.
/// "Máquina ocupada" manda o exercício para o fim da fila sem perder o que já foi feito.
class SessaoTreino extends StatefulWidget {
  final Diario s;
  final String k, tipo;
  const SessaoTreino({super.key, required this.s, required this.k, required this.tipo});
  @override
  State<SessaoTreino> createState() => _SessaoTreinoState();
}

class _SessaoTreinoState extends State<SessaoTreino> {
  late final Treino treino = treinoDe(widget.tipo)!;
  late List<String> fila; // ordem atual dos exercícios (chaves)
  int atual = 0;
  Timer? _timer;
  int descansoRestante = 0, descansoTotal = 0;
  final _scroll = ScrollController();

  Diario get s => widget.s;
  String get k => widget.k;
  Exercicio ex(String chave) => treino.ex.firstWhere((e) => e.k == chave);

  @override
  void initState() {
    super.initState();
    final d = s.dia(k);
    // Monta a fila: exercícios na ordem do plano, os deixados para depois vão para o fim.
    final pul = d.pulados.where((p) => treino.ex.any((e) => e.k == p)).toList();
    fila = [...treino.ex.map((e) => e.k).where((x) => !pul.contains(x)), ...pul];
    atual = fila.indexWhere((x) => !concluido(x));
    if (atual < 0) atual = 0;
    if (d.status != 'feito') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        s.alterar(k, (x) {
          x.tipo = widget.tipo;
          if (x.status == null || x.status == 'pulou') {
            x.status = 'comecou';
            x.inicio = agoraHM();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    Notificacoes.descansoCancelar();
    _scroll.dispose();
    super.dispose();
  }

  int seriesFeitas(String chave) {
    final e = ex(chave), v = variante(s.dias, e, k);
    return (s.dia(k).ex[v.id] ?? []).where((x) => x?.ok == true).length;
  }

  bool concluido(String chave) => seriesFeitas(chave) >= nSeries(ex(chave).s, k);
  bool deixadoPraDepois(String chave) => s.dia(k).pulados.contains(chave);

  DateTime? _fimDescanso;

  void _iniciarDescanso(int seg) {
    _timer?.cancel();
    _fimDescanso = DateTime.now().add(Duration(seconds: seg));
    setState(() {
      descansoTotal = seg;
      descansoRestante = seg;
    });
    _avisarDescanso();
    // A contagem é calculada pelo horário de término, então continua certa
    // mesmo se o app ficar em segundo plano.
    _timer = Timer.periodic(const Duration(milliseconds: 500), (t) {
      if (!mounted) return t.cancel();
      final r = (_fimDescanso!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
      if (r != descansoRestante) setState(() => descansoRestante = r < 0 ? 0 : r);
      if (r <= 0) {
        t.cancel();
        if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
          Notificacoes.descansoCancelar();
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
        }
      }
    });
  }

  void _avisarDescanso() {
    if (!s.lembretes.descanso || _fimDescanso == null) return;
    final chave = fila[atual], e = ex(chave);
    Notificacoes.descansoIniciar(_fimDescanso!, variante(s.dias, e, k).nome);
  }

  void _somarDescanso(int seg) {
    if (_fimDescanso == null) return;
    _fimDescanso = _fimDescanso!.add(Duration(seconds: seg));
    setState(() {
      descansoRestante += seg;
      descansoTotal += seg;
    });
    _avisarDescanso();
  }

  void _pararDescanso() {
    _timer?.cancel();
    _fimDescanso = null;
    Notificacoes.descansoCancelar();
    setState(() => descansoRestante = 0);
  }

  void _irPara(int i) {
    setState(() => atual = i.clamp(0, fila.length - 1));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _maquinaOcupada() {
    final chave = fila[atual];
    s.alterar(k, (d) {
      if (!d.pulados.contains(chave)) d.pulados.add(chave);
    });
    setState(() {
      fila.removeAt(atual);
      fila.add(chave);
      // próximo exercício ainda não concluído, a partir da mesma posição
      final prox = [for (var i = atual; i < fila.length; i++) i].firstWhere((i) => !concluido(fila[i]) && fila[i] != chave, orElse: () => atual);
      atual = prox;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('{0} ficou para o final.', [variante(s.dias, ex(chave), k).nome]))));
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _proximo() {
    final chave = fila[atual];
    if (concluido(chave)) s.alterar(k, (d) => d.pulados.remove(chave));
    final pend = [for (var i = 0; i < fila.length; i++) i].where((i) => i != atual && !concluido(fila[i])).toList();
    if (pend.isEmpty) {
      _finalizar();
      return;
    }
    final depois = pend.where((i) => i > atual);
    _irPara(depois.isNotEmpty ? depois.first : pend.first);
  }

  Future<void> _finalizar() async {
    final pendentes = fila.where((x) => !concluido(x)).toList();
    final nomes = pendentes.map((x) => variante(s.dias, ex(x), k).nome).toList();
    if (pendentes.isNotEmpty) {
      final ok = await showModalBottomSheet<bool>(
        context: context,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Titulo(tr('Finalizar com exercícios pendentes?'), size: 20),
              const SizedBox(height: 8),
              Pequeno(tr('Ainda faltam: {0}. O que você já fez fica salvo e os pendentes ficam marcados como não feitos.', [nomes.join(', ')]), muted: true),
              const SizedBox(height: 18),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Finalizar mesmo assim'))),
              const SizedBox(height: 8),
              OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Voltar ao treino'))),
            ],
          ),
        ),
      );
      if (ok != true) return;
    }
    _timer?.cancel();
    s.alterar(k, (d) {
      d.status = 'feito';
      d.fim = agoraHM();
      d.pulados = pendentes;
    });
    if (!mounted) return;
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => _Resumo(s: s, k: k, tipo: widget.tipo, fila: fila),
      ),
    );
  }

  /// Outras formas de fazer o mesmo exercício (máquina, polia, barra, halteres).
  void _trocarVariante(Exercicio e, Variante atualV) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final c = ctx.cores;
      return SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Titulo(tr('Fazer de outro jeito'), size: 20),
            const SizedBox(height: 4),
            Pequeno(
              tr('Mesmo músculo, outro equipamento. O app lembra a escolha nos próximos treinos e guarda as cargas de cada opção separadas.'),
              muted: true,
            ),
            const SizedBox(height: 12),
            for (final x in e.v)
              Builder(
                builder: (_) {
                  final uv = ultimaVez(s.dias, x.id, k), sel = x.id == atualV.id;
                  return Card(
                    elevation: 0,
                    color: sel ? c.accent.withValues(alpha: .12) : c.surface2,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: sel ? c.accent : Colors.transparent, width: 1.5),
                    ),
                    child: ListTile(
                      leading: Icon(_iconeEquip(x), color: c.accentDeep),
                      title: Text(x.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${equipamento(x)} · ${uv != null ? tr('última vez {0}: {1}', [fmtData(uv.k), fmtSets(uv.sets, tempo: x.tempo)]) : (temCargaAcademia(x) ? tr('primeira vez: o app pede um teste de carga') : tr('primeira vez'))}',
                      ),
                      trailing: sel ? Icon(Icons.check_circle_rounded, color: c.accent) : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        if (!sel) s.alterar(k, (dd) => dd.variante[e.k] = x.id);
                      },
                    ),
                  );
                },
              ),
          ],
        ),
      );
    },
  );

  IconData _iconeEquip(Variante v) => switch (v.inc) {
    'halter' => Icons.fitness_center_rounded,
    'barra' || 'smith' => Icons.horizontal_rule_rounded,
    'polia' => Icons.cable_rounded,
    'mochila' => Icons.backpack_outlined,
    'garrafa' => Icons.local_drink_outlined,
    null => Icons.accessibility_new_rounded,
    _ => Icons.precision_manufacturing_outlined,
  };

  void _visaoGeral() => showModalBottomSheet(
    context: context,
    builder: (ctx) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
      children: [
        Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 8), child: Titulo(tr('Exercícios de hoje'))),
        for (var i = 0; i < fila.length; i++) _itemVisao(ctx, i),
      ],
    ),
  );

  Widget _itemVisao(BuildContext ctx, int i) {
    final c = context.cores, chave = fila[i], e = ex(chave), v = variante(s.dias, e, k);
    final feito = concluido(chave), n = nSeries(e.s, k), f = seriesFeitas(chave);
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: i == atual ? c.accentSoft : null,
      leading: CircleAvatar(
        backgroundColor: feito ? c.accent : c.surface2,
        child: feito
            ? Icon(Icons.check, color: c.accentInk)
            : Text(
                '${i + 1}',
                style: TextStyle(color: c.ink, fontWeight: FontWeight.w700),
              ),
      ),
      title: Text(v.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(deixadoPraDepois(chave) && !feito ? tr('Deixado para depois · {0} de {1} séries', [f, n]) : tr('{0} de {1} séries', [f, n])),
      onTap: () {
        Navigator.pop(ctx);
        _irPara(i);
      },
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: s, builder: (context, _) => _corpo(context));

  Widget _corpo(BuildContext context) {
    final c = context.cores, chave = fila[atual], e = ex(chave), v = variante(s.dias, e, k), d = s.dia(k);
    final n = nSeries(e.s, k), r = faixa(e, v), poses = v.poses ?? e.poses, sets = d.ex[v.id] ?? [];
    final uv = ultimaVez(s.dias, v.id, k), sg = sugestao(e, v, uv, k);
    final double? defKg = soPesoDoCorpo(v)
        ? null
        : (uv != null ? uv.sets.whereType<Serie>().where((x) => x.kg != null).lastOrNull?.kg : (rx == null ? v.ref : null));
    final feitos = fila.where(concluido).length;
    final total = n > sets.length ? n : sets.length;
    final ultimoPendente = fila.where((x) => !concluido(x) && x != chave).isEmpty;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.close), tooltip: tr('Sair (o progresso fica salvo)'), onPressed: () => Navigator.pop(context)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(infoTipo(widget.tipo).nome, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Text(tr('Exercício {0} de {1} · {2} concluídos', [atual + 1, fila.length, feitos]), style: TextStyle(fontSize: 12.5, color: c.muted)),
          ],
        ),
        actions: [IconButton(icon: const Icon(Icons.format_list_numbered_rounded), tooltip: tr('Ver todos'), onPressed: _visaoGeral)],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Barra(feitos / fila.length, altura: 6)),
        ),
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: espacar([
          Row(
            children: [
              Expanded(child: Titulo(v.nome, size: 24)),
              if (deixadoPraDepois(chave)) Pill(tr('voltou da fila'), tom: TomPill.warn, icone: Icons.replay_rounded),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Pill(tr('{0} séries', [n]), tom: TomPill.ok, icone: Icons.repeat_rounded),
              Pill('${r[0]}–${r[1]} ${v.tempo ? tr('segundos') : tr('repetições')}', tom: TomPill.ok, icone: Icons.tag_rounded),
              Pill('descanso ${descansoDe(e)}', icone: Icons.timer_outlined),
            ],
          ),
          if (e.v.length > 1)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Pill(equipamento(v), icone: _iconeEquip(v)),
                TextButton.icon(
                  onPressed: () => _trocarVariante(e, v),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                  label: Text(tr('Fazer de outro jeito ({0})', [e.v.length - 1])),
                ),
              ],
            ),
          ParPoses(poses[0], tr('Início'), poses[1], poses[1] == 'plankBad' ? tr('Errado: quadril caído') : tr('Fim')),
          CartaoVideo(s: s, varianteId: v.id, nome: v.nome, padrao: v.yt),
          _comoFazer(c, v.tec ?? e.tec, e),
          if (v.musculos ?? e.musculos case final m?)
            Cartao(
              gap: 10,
              children: [
                Row(
                  children: [
                    Icon(Icons.accessibility_new_rounded, size: 20, color: c.accentDeep),
                    const SizedBox(width: 8),
                    Titulo(tr('Músculos trabalhados'), size: 16),
                  ],
                ),
                MapaMusculos(principais: m.p, secundarios: m.s),
              ],
            ),
          if (sg.isNotEmpty) Nota(sg, icone: Icons.trending_up_rounded),
          if (uv != null) Pequeno(tr('Última vez ({0}): {1}', [fmtData(uv.k), fmtSets(uv.sets, tempo: v.tempo)]), muted: true),
          if (uv == null && temCargaAcademia(v) && !sets.any((x) => x != null && x.temDado)) _TesteCarga(s: s, k: k, v: v, r: r, n: n),
          _tabelaSeries(c, v, r, total, sets, defKg, e),
        ], 16),
      ),
      bottomNavigationBar: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (descansoTotal > 0) _barraDescanso(c),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: concluido(chave) || fila.length < 2 ? null : _maquinaOcupada,
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: Text(isCasa(widget.tipo) ? tr('Deixar para depois') : tr('Máquina ocupada')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: ultimoPendente ? _finalizar : _proximo,
                      icon: Icon(ultimoPendente ? Icons.flag_rounded : Icons.arrow_forward_rounded),
                      label: Text(ultimoPendente ? tr('Finalizar') : tr('Próximo')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _comoFazer(Cores c, String tec, Exercicio e) {
    final passos = passosDe(tec);
    return Cartao(
      gap: 10,
      children: [
        Row(
          children: [
            Icon(Icons.menu_book_rounded, size: 20, color: c.accentDeep),
            const SizedBox(width: 8),
            Titulo(tr('Como fazer'), size: 16),
          ],
        ),
        for (var i = 0; i < passos.length; i++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: c.accentSoft, shape: BoxShape.circle),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c.accentDeep),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(passos[i], style: const TextStyle(fontSize: 14.5, height: 1.4)),
                ),
              ),
            ],
          ),
        Pequeno(tr('Intensidade: {0}.', [rirTexto(k)]), muted: true),
        if (e.guia != null) Link(tr('Ver no guia completo'), '${plano.guia}#${e.guia}'),
      ],
    );
  }

  Widget _tabelaSeries(Cores c, Variante v, List<int> r, int total, List<Serie?> sets, double? defKg, Exercicio e) {
    void mexe(int i, void Function(Serie se) fn) => s.alterar(k, (x) {
      final a = x.ex[v.id] ??= [];
      while (a.length <= i) {
        a.add(null);
      }
      fn(a[i] ??= Serie());
    });
    final cab = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, letterSpacing: .8, color: c.muted);
    return Cartao(
      gap: 10,
      children: [
        Row(
          children: [
            SizedBox(width: 46, child: Text(tr('SÉRIE'), style: cab)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(soPesoDoCorpo(v) ? '' : (temCargaAcademia(v) ? tr('CARGA (KG)') : tr('KG (OPCIONAL)')), textAlign: TextAlign.center, style: cab),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(v.tempo ? 'SEGUNDOS' : tr('REPETIÇÕES'), textAlign: TextAlign.center, style: cab),
            ),
            const SizedBox(width: 8),
            const SizedBox(width: 52),
          ],
        ),
        for (var i = 0; i < total; i++) _linhaSerie(c, i, i < sets.length ? sets[i] : null, v, r, defKg, e, mexe),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: () => mexe(total, (_) {}), icon: const Icon(Icons.add, size: 18), label: Text(tr('Adicionar série'))),
        ),
      ],
    );
  }

  Widget _linhaSerie(Cores c, int i, Serie? sr, Variante v, List<int> r, double? defKg, Exercicio e, void Function(int, void Function(Serie)) mexe) {
    final ok = sr?.ok ?? false;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      decoration: BoxDecoration(color: ok ? c.okSoft : Colors.transparent, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Text(
              '${i + 1}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ok ? c.accentDeep : c.muted),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: soPesoDoCorpo(v)
                ? Text(
                    tr('peso do corpo'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  )
                : CampoSalva(
                    centro: true,
                    grande: true,
                    teclado: tecladoDecimal,
                    valor: sr?.kg != null ? fmtKg(sr!.kg) : '',
                    dica: defKg != null ? fmtKg(defKg) : (temCargaAcademia(v) ? '—' : 'mochila'),
                    onSalvar: (t) => mexe(i, (se) => se.kg = num_(t)),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: CampoSalva(
              centro: true,
              grande: true,
              teclado: TextInputType.number,
              valor: sr?.reps?.toString() ?? '',
              dica: '${r[0]}–${r[1]}',
              onSalvar: (t) => mexe(i, (se) => se.reps = num_(t)?.round()),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 52,
            height: 52,
            child: IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: ok ? c.accent : c.surface2,
                foregroundColor: ok ? c.accentInk : c.muted,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              tooltip: ok ? tr('Desmarcar série') : tr('Série feita'),
              icon: const Icon(Icons.check_rounded, size: 26),
              onPressed: () {
                FocusScope.of(context).unfocus();
                if (ok) {
                  mexe(i, (se) => se.ok = false);
                  return;
                }
                mexe(i, (se) {
                  if (se.kg == null && defKg != null) se.kg = defKg;
                  if (se.reps == null && v.tempo) se.reps = r[0];
                  se.ok = true;
                });
                HapticFeedback.mediumImpact();
                // Descansa se ainda faltam séries deste exercício
                _iniciarDescanso(segundosDe(descansoDe(e)));
                if (nSeries(e.s, k) - seriesFeitas(e.k) <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Exercício concluído! Descanse e toque em Próximo.'))));
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraDescanso(Cores c) {
    final acabou = descansoRestante <= 0;
    final m = descansoRestante ~/ 60, sg = descansoRestante % 60;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(color: acabou ? c.accent : c.ink, borderRadius: BorderRadius.circular(18)),
      child: Row(
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: CircularProgressIndicator(
              value: descansoTotal > 0 ? (descansoRestante / descansoTotal).clamp(0, 1) : 0,
              strokeWidth: 4,
              color: acabou ? c.accentInk : c.accent,
              backgroundColor: Colors.white24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  acabou ? tr('Descanso concluído') : tr('Descanso'),
                  style: TextStyle(color: acabou ? c.accentInk : Colors.white70, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
                Text(
                  acabou ? tr('Bora para a próxima série!') : '$m:${pad(sg)}',
                  style: TextStyle(color: acabou ? c.accentInk : Colors.white, fontSize: acabou ? 16 : 24, fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
          if (!acabou)
            TextButton(
              onPressed: () => _somarDescanso(15),
              child: const Text('+15 s', style: TextStyle(color: Colors.white)),
            ),
          TextButton(
            onPressed: () {
              _pararDescanso();
              setState(() => descansoTotal = 0);
            },
            child: Text(
              acabou ? 'OK' : tr('Pular'),
              style: TextStyle(color: acabou ? c.accentInk : Colors.white, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tela de parabéns e resumo ao finalizar.
class _Resumo extends StatelessWidget {
  final Diario s;
  final String k, tipo;
  final List<String> fila;
  const _Resumo({required this.s, required this.k, required this.tipo, required this.fila});
  @override
  Widget build(BuildContext context) {
    final c = context.cores, d = s.dia(k), trn = treinoDe(tipo)!;
    var series = 0, reps = 0;
    var volume = 0.0;
    for (final e in trn.ex) {
      final v = variante(s.dias, e, k);
      for (final x in (d.ex[v.id] ?? []).whereType<Serie>().where((x) => x.ok)) {
        series++;
        volume += (x.kg ?? 0) * (x.reps ?? 0);
        if (!v.tempo) reps += x.reps ?? 0;
      }
    }
    final ini = hm2min(d.inicio), fim = hm2min(d.fim);
    final dur = (ini != null && fim != null) ? ((fim - ini) % 1440) : null;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          children: espacar([
            Center(
              child: IconeQuadro(Icons.emoji_events_rounded, tam: 88, fundo: c.accent, cor: c.accentInk),
            ),
            Center(child: Titulo(tr('Treino concluído{0}!', [s.primeiroNome.isNotEmpty ? ', ${s.primeiroNome}' : '']), size: 26)),
            Center(child: Pequeno('${infoTipo(tipo).nome} · ${fmtDiaLongo(k)}', muted: true)),
            Linha3([
              Metrica(icone: Icons.timer_outlined, valor: dur != null ? '$dur min' : '—', rotulo: tr('duração')),
              Metrica(icone: Icons.repeat_rounded, valor: '$series', rotulo: tr('séries feitas')),
              if (volume > 0 || !isCasa(tipo))
                Metrica(icone: Icons.scale_outlined, valor: '${(volume / 1000).toStringAsFixed(1).dec} t', rotulo: tr('carga total'))
              else
                Metrica(icone: Icons.tag_rounded, valor: '$reps', rotulo: tr('repetições')),
            ]),
            Cartao(
              children: [
                Titulo(tr('Exercícios'), size: 17),
                for (final e in trn.ex)
                  Builder(
                    builder: (_) {
                      final v = variante(s.dias, e, k), st = (d.ex[v.id] ?? []).whereType<Serie>().where((x) => x.ok).toList();
                      final pulado = d.pulados.contains(e.k);
                      return Row(
                        children: [
                          Icon(pulado ? Icons.remove_circle_outline : Icons.check_circle_rounded, color: pulado ? c.warn : c.accent, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(v.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                          ),
                          Text(
                            pulado ? tr('não feito') : fmtSets(st, tempo: v.tempo),
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                        ],
                      );
                    },
                  ),
              ],
            ),
            if (recordesBatidos(s.dias, k) case final novos when novos.isNotEmpty)
              Cartao(
                children: [
                  Row(
                    children: [
                      Icon(Icons.emoji_events_rounded, color: c.accentDeep),
                      const SizedBox(width: 8),
                      Titulo(novos.length == 1 ? tr('Novo recorde!') : tr('{0} recordes novos!', [novos.length]), size: 17),
                    ],
                  ),
                  for (final r in novos)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(nomeVariante(r.id), style: const TextStyle(fontWeight: FontWeight.w600)),
                        Pequeno(
                          r.carga
                              ? tr('{0} kg × {1}, antes {2} kg × {3}', [fmtKg(r.hoje.maxKg), r.hoje.repsNoMax, fmtKg(r.antes.maxKg), r.antes.repsNoMax])
                              : tr('Mais repetições: força estimada {0} kg, antes {1} kg', [fmtKg(r.hoje.forca.round()), fmtKg(r.antes.forca.round())]),
                          muted: true,
                        ),
                      ],
                    ),
                ],
              ),
            Nota(
              tr('Agora: refeição com proteína nas próximas 2 horas (ex.: 150 g de frango ou 3 ovos) e boa noite de sono.'),
              icone: Icons.restaurant_rounded,
            ),
            FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Concluir'))),
          ], 18),
        ),
      ),
    );
  }
}

/// Teste de carga: a pessoa faz uma série com um peso leve, anota quantas repetições
/// conseguiu e o app calcula a carga das séries de trabalho.
class _TesteCarga extends StatefulWidget {
  final Diario s;
  final String k;
  final Variante v;
  final List<int> r;
  final int n;
  const _TesteCarga({required this.s, required this.k, required this.v, required this.r, required this.n});
  @override
  State<_TesteCarga> createState() => _TesteCargaState();
}

class _TesteCargaState extends State<_TesteCarga> {
  final _kg = TextEditingController(), _reps = TextEditingController();
  String? _erro;

  double get _passo => switch (widget.v.inc) {
    'halter' => 1,
    'leg' => 5,
    _ => 2.5,
  };

  void _calcular() {
    final kg = double.tryParse(_kg.text.trim().replaceAll(',', '.')), reps = int.tryParse(_reps.text.trim());
    if (kg == null || reps == null || kg <= 0 || reps < 1) {
      setState(() => _erro = tr('Preencha o peso e quantas repetições você fez.'));
      return;
    }
    if (reps > 20) {
      setState(() => _erro = tr('Passou de 20 repetições: o peso está leve demais para calcular. Suba um pouco e teste de novo.'));
      return;
    }
    final sobra = sobraReps(widget.k) + (rx?.liberacao == true ? 1 : 0);
    final carga = cargaDeTrabalho(kg, reps, widget.r[1], sobra, passo: _passo)!;
    widget.s.alterar(widget.k, (d) => d.ex[widget.v.id] = [for (var i = 0; i < widget.n; i++) Serie(kg: carga)]);
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Sua carga: {0} kg{1}. Já preenchi as séries.', [fmtKg(carga), widget.v.inc == 'halter' ? tr(' em cada halter') : '']))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Cartao(
      cor: c.accentSoft,
      children: [
        Row(
          children: [
            IconeQuadro(Icons.calculate_outlined, fundo: c.surface),
            const SizedBox(width: 12),
            Expanded(child: Titulo(tr('Teste de carga'), size: 17)),
          ],
        ),
        Text(
          tr(
            '1. Escolha um peso que pareça leve{0}.\n2. Faça as repetições com boa forma e pare quando sentir que só aguentaria mais 2 ou 3.\n3. Anote o peso e quantas fez. O app calcula o peso para {1}–{2} repetições.',
            [widget.v.inc == 'halter' ? tr(' (em cada halter)') : '', widget.r[0], widget.r[1]],
          ),
          style: TextStyle(height: 1.5, color: c.ink),
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _kg,
                keyboardType: tecladoDecimal,
                decoration: InputDecoration(labelText: tr('Peso do teste'), suffixText: 'kg'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _reps,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('Repetições')),
              ),
            ),
          ],
        ),
        if (_erro != null) Pequeno(_erro!, cor: c.warn),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(onPressed: _calcular, icon: const Icon(Icons.auto_fix_high_rounded), label: Text(tr('Calcular minha carga'))),
        ),
      ],
    );
  }
}
