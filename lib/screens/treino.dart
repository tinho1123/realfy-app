import 'package:material_ui/material_ui.dart';

import '../data/alongamentos.dart';
import '../logic/regras.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'catalogo.dart';
import 'historico.dart';
import 'monte_treino.dart';
import '../servicos/compras.dart';
import 'sessao_alongamento.dart';
import 'sessao_cardio.dart';
import 'sessao_treino.dart';

class InfoTipo {
  final String nome, sub;
  final IconData icone;
  const InfoTipo(this.nome, this.sub, this.icone);
}

InfoTipo infoTipo(String t) => isPersonalizado(t)
    ? InfoTipo(nomeTipo(t), treinoDe(t)?.sub ?? 'Este treino foi apagado', Icons.edit_note_rounded)
    : switch (t) {
        'A' => InfoTipo('Treino A', plano.treinos['A']!.sub, Icons.fitness_center_rounded),
        'B' => InfoTipo('Treino B', plano.treinos['B']!.sub, Icons.directions_run_rounded),
        'C' => InfoTipo('Treino C', plano.treinos['C']!.sub, Icons.sports_gymnastics_rounded),
        'cardio' => const InfoTipo('Cardio leve', '20–30 min + alongar', Icons.favorite_rounded),
        'alongamento' => const InfoTipo('Alongamento', '10 minutos, 7 posições', Icons.self_improvement_rounded),
        _ => const InfoTipo('Descanso', 'Recuperação: o músculo cresce aqui', Icons.spa_rounded),
      };

/// Último dia (antes de hoje ou hoje) em que esse treino foi concluído.
String? ultimoFeito(Diario s, String tipo) {
  final ks = s.dias.keys.toList()..sort((a, b) => b.compareTo(a));
  for (final k in ks) {
    final d = s.dias[k]!;
    if (tipo == 'alongamento' ? d.along : (d.tipo == tipo && d.status == 'feito')) return k;
  }
  return null;
}

/// Aba Treino: escolher o que treinar hoje.
class TelaTreino extends StatelessWidget {
  final Diario s;
  final String k;
  const TelaTreino({super.key, required this.s, required this.k});

  void abrir(BuildContext context, String tipo) {
    if (isMusc(tipo) && (treinoDe(tipo)?.ex.isEmpty ?? true)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Este treino não tem exercícios. Edite e adicione pelo menos 1.')));
      return;
    }
    final rota = switch (tipo) {
      'cardio' => MaterialPageRoute(
        builder: (_) => SessaoCardio(s: s, k: k),
      ),
      'alongamento' => MaterialPageRoute(
        builder: (_) => SessaoAlongamento(s: s, k: k),
      ),
      _ => MaterialPageRoute(
        builder: (_) => SessaoTreino(s: s, k: k, tipo: tipo),
      ),
    };
    Navigator.push(context, rota);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, d = s.dia(k);
    final sugerido = semanaPadrao[diaSemana(k)] ?? 'descanso';
    final atual = d.tipo ?? sugerido;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: espacar([
        const Titulo('Treino', size: 30),
        Pequeno('Semana ${semanaCiclo(k).clamp(1, 99)} do ciclo · ${rirTexto(k)}.', muted: true),
        if (d.status == 'feito')
          Nota('Treino de hoje concluído${d.fim != null ? ' às ${d.fim}' : ''}: ${resumoTreino(s.dias, k)}', icone: Icons.emoji_events_outlined)
        else if (d.status == 'comecou' && treinoDe(atual) != null)
          Cartao(
            cor: c.accentSoft,
            onTap: () => abrir(context, atual),
            children: [
              Row(
                children: [
                  IconeQuadro(Icons.play_arrow_rounded, fundo: c.accent, cor: c.accentInk),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Titulo('Continuar ${infoTipo(atual).nome}', size: 17), Pequeno('Começou às ${d.inicio ?? '--:--'}', muted: true)],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.muted),
                ],
              ),
            ],
          ),
        const Secao('Escolha o treino'),
        for (final t in ['A', 'B', 'C']) _opcao(context, c, t, sugerido == t),
        _cartaoSemana(context, c),
        Secao(
          'Meus treinos',
          acao: s.liberado(produtoMonteSeuTreino) && s.treinos.isNotEmpty
              ? TextButton.icon(onPressed: () => abrirMonteSeuTreino(context, s, k), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Novo'))
              : null,
        ),
        for (final t in s.treinos.values) _opcao(context, c, t.tipo, sugerido == t.tipo),
        if (s.treinos.isEmpty || !s.liberado(produtoMonteSeuTreino)) _cartaoMonte(context, c),
        const Secao('Condicionamento'),
        Row(
          children: [
            Expanded(child: _opcaoPequena(context, c, 'cardio', sugerido == 'cardio')),
            const SizedBox(width: 12),
            Expanded(child: _opcaoPequena(context, c, 'alongamento', false)),
          ],
        ),
        if (sugerido == 'descanso')
          const Nota('Hoje é dia de descanso no plano. Se quiser se mexer, prefira cardio leve ou alongamento.', icone: Icons.spa_outlined),
        const Secao('Exercícios'),
        Cartao(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TelaCatalogo(s: s, k: k),
            ),
          ),
          children: [
            Row(
              children: [
                const IconeQuadro(Icons.menu_book_rounded),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Titulo('Catálogo de exercícios', size: 16), Pequeno('Todos os exercícios e os músculos que cada um trabalha', muted: true)],
                  ),
                ),
                Icon(Icons.chevron_right, color: c.muted),
              ],
            ),
          ],
        ),
        const Secao('Progresso'),
        Cartao(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TelaHistorico(s: s, k: k),
            ),
          ),
          children: [
            Row(
              children: [
                const IconeQuadro(Icons.show_chart_rounded),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Titulo('Histórico e evolução', size: 16), Pequeno('Recordes, cargas por exercício e últimos 28 dias', muted: true)],
                  ),
                ),
                Icon(Icons.chevron_right, color: c.muted),
              ],
            ),
          ],
        ),
      ], 14),
    );
  }

  Widget _cartaoSemana(BuildContext context, Cores c) => Cartao(
    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaMinhaSemana(s: s))),
    gap: 10,
    children: [
      Row(
        children: [
          const IconeQuadro(Icons.calendar_month_rounded),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Titulo('Minha semana', size: 16),
                Pequeno(s.semana == null ? 'Semana do plano · toque para escolher os seus dias' : 'Configurada por você · toque para mudar', muted: true),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: c.muted),
        ],
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final dd in [1, 2, 3, 4, 5, 6, 0])
            Builder(
              builder: (_) {
                final t = semanaPadrao[dd] ?? 'descanso', hojeD = dd == diaSemana(k);
                return Column(
                  children: [
                    Text(
                      dias[dd].substring(0, 3),
                      style: TextStyle(fontSize: 11.5, color: hojeD ? c.accentDeep : c.muted, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: isMusc(t) ? c.accent : c.surface2,
                      child: Text(
                        siglaTipo(t),
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: isMusc(t) ? c.accentInk : c.muted),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    ],
  );

  Widget _cartaoMonte(BuildContext context, Cores c) {
    final liberado = s.liberado(produtoMonteSeuTreino);
    return Cartao(
      onTap: () => abrirMonteSeuTreino(context, s, k),
      cor: c.accentSoft,
      children: [
        Row(
          children: [
            IconeQuadro(Icons.edit_note_rounded, fundo: c.accent, cor: c.accentInk),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Titulo('Monte seu treino', size: 16),
                      if (!liberado) ...[const SizedBox(width: 8), const Pill('pagamento único', icone: Icons.lock_outline_rounded)],
                    ],
                  ),
                  Pequeno(
                    liberado ? 'Crie o seu primeiro treino com os exercícios do catálogo' : 'Escolha exercícios, séries, repetições e descanso do seu jeito',
                    muted: true,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: c.muted),
          ],
        ),
      ],
    );
  }

  Widget _opcao(BuildContext context, Cores c, String t, bool sugerido) {
    final info = infoTipo(t), tr = treinoDe(t)!, ult = ultimoFeito(s, t), tp = personalizadoDe(t);
    final minutos = tr.ex.length * 8;
    return Cartao(
      onTap: () => abrir(context, t),
      cor: sugerido ? c.surface : null,
      children: [
        Row(
          children: [
            IconeQuadro(info.icone, tam: 52, fundo: sugerido ? c.accent : c.accentSoft, cor: sugerido ? c.accentInk : c.accentDeep),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Titulo(info.nome, size: 18),
                      if (sugerido) ...[const SizedBox(width: 8), const Pill('hoje', tom: TomPill.cheio)],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Pequeno(info.sub, muted: true),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    children: [
                      _meta(c, Icons.list_alt_rounded, '${tr.ex.length} exercícios'),
                      _meta(c, Icons.timer_outlined, '~$minutos min'),
                      if (ult != null) _meta(c, Icons.history_rounded, fmtData(ult)),
                    ],
                  ),
                ],
              ),
            ),
            if (tp != null)
              IconButton(
                tooltip: 'Editar treino',
                icon: Icon(Icons.edit_outlined, color: c.muted),
                onPressed: () => abrirMonteSeuTreino(context, s, k, editar: tp),
              )
            else
              Icon(Icons.chevron_right, color: c.muted),
          ],
        ),
      ],
    );
  }

  Widget _opcaoPequena(BuildContext context, Cores c, String t, bool sugerido) {
    final info = infoTipo(t), ult = ultimoFeito(s, t);
    return Cartao(
      onTap: () => abrir(context, t),
      gap: 8,
      children: [
        Row(
          children: [
            IconeQuadro(info.icone, fundo: sugerido ? c.accent : null, cor: sugerido ? c.accentInk : null),
            const Spacer(),
            if (sugerido) const Pill('hoje', tom: TomPill.cheio),
          ],
        ),
        Titulo(info.nome, size: 16),
        Pequeno(t == 'alongamento' ? '${alongamentos.length} posições · 10 min' : info.sub, muted: true),
        if (ult != null) _meta(c, Icons.history_rounded, fmtData(ult)),
      ],
    );
  }

  Widget _meta(Cores c, IconData i, String t) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(i, size: 14, color: c.muted),
      const SizedBox(width: 4),
      Text(
        t,
        style: TextStyle(fontSize: 12.5, color: c.muted, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
