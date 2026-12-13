import 'package:material_ui/material_ui.dart';

import '../data/alongamentos.dart';
import '../logic/regras.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'catalogo.dart';
import 'monte_treino.dart';
import '../servicos/compras.dart';
import 'sessao_alongamento.dart';
import 'sessao_cardio.dart';
import 'sessao_treino.dart';
import '../l10n/tr.dart';

class InfoTipo {
  final String nome, sub;
  final IconData icone;
  const InfoTipo(this.nome, this.sub, this.icone);
}

InfoTipo infoTipo(String t) => isPersonalizado(t)
    ? InfoTipo(nomeTipo(t), treinoDe(t)?.sub ?? tr('Este treino foi apagado'), Icons.edit_note_rounded)
    : switch (t) {
        'A' => InfoTipo(tr('Treino A'), plano.treinos['A']!.sub, Icons.fitness_center_rounded),
        'B' => InfoTipo(tr('Treino B'), plano.treinos['B']!.sub, Icons.directions_run_rounded),
        'C' => InfoTipo(tr('Treino C'), plano.treinos['C']!.sub, Icons.sports_gymnastics_rounded),
        'CA' || 'CB' || 'CC' => InfoTipo(nomeTipo(t), plano.treinos[t]!.sub, Icons.home_rounded),
        'cardio' => InfoTipo(tr('Cardio leve'), tr('20–30 min + alongar'), Icons.favorite_rounded),
        'alongamento' => InfoTipo(tr('Alongamento'), tr('10 minutos, 7 posições'), Icons.self_improvement_rounded),
        _ => InfoTipo(tr('Descanso'), tr('Recuperação: o músculo cresce aqui'), Icons.spa_rounded),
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

/// Abre a sessão do treino (musculação, cardio ou alongamento) direto.
void abrirTreino(BuildContext context, Diario s, String k, String tipo) {
  if (isMusc(tipo) && (treinoDe(tipo)?.ex.isEmpty ?? true)) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Este treino não tem exercícios. Edite e adicione pelo menos 1.'))));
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

/// Cartão verde de destaque: a ação principal da tela.
class CartaoDestaque extends StatelessWidget {
  final String rotulo, titulo, sub;
  final IconData icone;
  final String? botao;
  final IconData? iconeBotao;
  final VoidCallback? onPressed;
  final bool apagado;

  /// Ação secundária (texto), embaixo do botão principal.
  final String? botao2;
  final IconData? iconeBotao2;
  final VoidCallback? onPressed2;
  const CartaoDestaque({
    super.key,
    required this.rotulo,
    required this.titulo,
    required this.sub,
    required this.icone,
    this.botao,
    this.iconeBotao,
    this.onPressed,
    this.apagado = false,
    this.botao2,
    this.iconeBotao2,
    this.onPressed2,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: apagado ? [c.accentDeep, c.accentDeep] : const [Color(0xFF1DB954), Color(0xFF0B7A3B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Sobre(rotulo, cor: Colors.white70),
              const Spacer(),
              Icon(icone, color: Colors.white, size: 26),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            titulo,
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -.5),
          ),
          const SizedBox(height: 4),
          Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 14)),
          if (botao != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF0B6B32),
                minimumSize: const Size.fromHeight(50),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              onPressed: onPressed,
              icon: Icon(iconeBotao ?? Icons.play_arrow_rounded),
              label: Text(botao!),
            ),
          ],
          if (botao2 != null) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
              onPressed: onPressed2,
              icon: Icon(iconeBotao2 ?? Icons.home_rounded, size: 20),
              label: Text(botao2!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Destaque do treino de hoje (usado no Hoje e no Treino).
Widget cartaoTreinoHoje(BuildContext context, Diario s, String k, {String? rotulo}) {
  final d = s.dia(k), tipo = tipoDo(s.dias, k), info = infoTipo(tipo), feito = d.status == 'feito';
  if (tipo == 'descanso') {
    return CartaoDestaque(
      rotulo: tr('Hoje'),
      titulo: tr('Descanso'),
      sub: tr('Recuperação: o músculo cresce aqui. Caminhada leve está liberada.'),
      icone: info.icone,
    );
  }
  final trn = isMusc(tipo) ? treinoDe(tipo) : null;
  final sub = trn != null ? tr('{0} · {1} exercícios · ~{2} min', [info.sub, trn.ex.length, trn.ex.length * 8]) : info.sub;
  final previsto = semanaPadrao[diaSemana(k)] ?? 'descanso';
  final String? alternativa = feito
      ? null
      : (isMusc(tipo) && !isCasa(tipo))
      ? tr('Não vai dar para ir? Treinar em casa hoje')
      : (isCasa(tipo) && isMusc(previsto) && !isCasa(previsto))
      ? tr('Voltar para o {0}', [nomeTipo(previsto)])
      : null;
  return CartaoDestaque(
    rotulo: feito
        ? tr('Treino concluído{0}', [
            d.fim != null ? tr(' às {0}', [d.fim]) : '',
          ])
        : rotulo ?? tr('Treino de hoje'),
    titulo: info.nome,
    sub: sub,
    icone: info.icone,
    apagado: feito,
    botao: feito ? tr('Ver treino') : (d.status == 'comecou' ? tr('Continuar treino') : tr('Começar treino')),
    iconeBotao: feito ? Icons.check_circle : Icons.play_arrow_rounded,
    onPressed: () => abrirTreino(context, s, k, tipo),
    botao2: alternativa,
    iconeBotao2: isCasa(tipo) ? Icons.fitness_center_rounded : Icons.home_rounded,
    onPressed2: alternativa == null ? null : (isCasa(tipo) ? () => trocarTreinoDoDia(s, k, previsto) : () => escolherTreinoEmCasa(context, s, k)),
  );
}

/// Troca o treino do dia (sem abrir a sessão). As séries já feitas continuam salvas.
void trocarTreinoDoDia(Diario s, String k, String tipo) => s.alterar(k, (d) => d.tipo = tipo);

/// "Treinar em casa hoje": escolhe um dos treinos em casa (o equivalente ao de hoje vem
/// sugerido), troca o treino do dia e abre a sessão guiada.
Future<void> escolherTreinoEmCasa(BuildContext context, Diario s, String k) async {
  final hojeT = tipoDo(s.dias, k), sugerido = equivalenteCasa(hojeT);
  final opcoes = [...tiposCasa, for (final t in s.treinos.values.where((t) => t.local == 'casa')) t.tipo];
  final escolhido = await showModalBottomSheet<String>(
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
            Titulo(tr('Treinar em casa hoje'), size: 20),
            const SizedBox(height: 4),
            Pequeno(
              tr(
                'Sem equipamento: peso do corpo, uma mochila com livros e garrafas de água. Mesmo passo a passo, com vídeo, séries e descanso. O treino de hoje passa a ser o de casa.',
              ),
              muted: true,
            ),
            const SizedBox(height: 12),
            for (final t in opcoes)
              Builder(
                builder: (_) {
                  final trn = treinoDe(t), sel = t == sugerido;
                  return Card(
                    elevation: 0,
                    color: sel ? c.accent.withValues(alpha: .12) : c.surface2,
                    margin: const EdgeInsets.only(bottom: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: sel ? c.accent : Colors.transparent, width: 1.5),
                    ),
                    child: ListTile(
                      leading: Icon(isPersonalizado(t) ? Icons.edit_note_rounded : Icons.home_rounded, color: c.accentDeep),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(nomeTipo(t), style: const TextStyle(fontWeight: FontWeight.w700)),
                          ),
                          if (sel) ...[const SizedBox(width: 8), Pill(tr('sugerido'), tom: TomPill.cheio)],
                        ],
                      ),
                      subtitle: Text(tr('{0} · {1} exercícios', [infoTipo(t).sub, trn?.ex.length ?? 0])),
                      onTap: () => Navigator.pop(ctx, t),
                    ),
                  );
                },
              ),
          ],
        ),
      );
    },
  );
  if (escolhido == null || !context.mounted) return;
  trocarTreinoDoDia(s, k, escolhido);
  abrirTreino(context, s, k, escolhido);
}

/// Aba Treino: o treino de hoje em destaque, os outros treinos e o que dá para organizar.
class TelaTreino extends StatelessWidget {
  final Diario s;
  final String k;
  const TelaTreino({super.key, required this.s, required this.k});

  void abrir(BuildContext context, String tipo) => abrirTreino(context, s, k, tipo);

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final hojeT = tipoDo(s.dias, k);
    final emCasa = s.perfil?.emCasa ?? false;
    final academia = [
      for (final t in ['A', 'B', 'C'])
        if (t != hojeT) t,
      for (final t in s.treinos.values)
        if (t.local != 'casa' && t.tipo != hojeT) t.tipo,
    ];
    final casa = [
      for (final t in tiposCasa)
        if (t != hojeT) t,
      for (final t in s.treinos.values)
        if (t.local == 'casa' && t.tipo != hojeT) t.tipo,
    ];
    final secaoAcademia = [Secao(emCasa ? tr('Treinos na academia') : tr('Outros treinos')), for (final t in academia) _opcao(context, c, t, false)];
    final secaoCasa = [
      Secao(tr('Treinos em casa (sem equipamento)')),
      if (!emCasa) Pequeno(tr('Para os dias em que não dá para ir à academia. Também dá para trocar pelo cartão de hoje.'), muted: true),
      for (final t in casa) _opcao(context, c, t, false),
    ];
    final liberado = s.liberado(produtoMonteSeuTreino);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      children: espacar([
        Titulo(tr('Treino'), size: 30),
        Pequeno(tr('Semana {0} de 8 do seu plano · {1}.', [semanaCiclo(k).clamp(1, 99), rirTexto(k)]), muted: true),
        _semanaCompacta(context, c),
        cartaoTreinoHoje(context, s, k, rotulo: tr('Hoje')),
        if (emCasa) ...[...secaoCasa, ...secaoAcademia] else ...[...secaoAcademia, ...secaoCasa],
        Row(
          children: [
            Expanded(child: _opcaoPequena(context, c, 'cardio', hojeT == 'cardio')),
            const SizedBox(width: 12),
            Expanded(child: _opcaoPequena(context, c, 'alongamento', false)),
          ],
        ),
        Secao(tr('Organizar')),
        _cartaoSemana(context, c),
        if (liberado && s.treinos.isNotEmpty)
          _linkCartao(
            context,
            c,
            Icons.add_rounded,
            tr('Montar outro treino'),
            tr('Escolha exercícios, séries e descanso'),
            () => abrirMonteSeuTreino(context, s, k),
          )
        else
          _cartaoMonte(context, c),
        _linkCartao(
          context,
          c,
          Icons.menu_book_rounded,
          tr('Catálogo de exercícios'),
          tr('Todos os exercícios, com vídeo e músculos trabalhados'),
          () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TelaCatalogo(s: s, k: k),
            ),
          ),
        ),
      ], 14),
    );
  }

  Widget _linkCartao(BuildContext context, Cores c, IconData ic, String t, String sub, VoidCallback onTap) => Cartao(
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

  /// Os 7 dias da semana numa linha; toque para mudar os dias.
  Widget _semanaCompacta(BuildContext context, Cores c) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaMinhaSemana(s: s))),
    child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: _diasDaSemana(c)),
  );

  Widget _diasDaSemana(Cores c) => Row(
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
                  style: TextStyle(fontSize: 11.5, color: hojeD ? c.accentDeep : c.muted, fontWeight: FontWeight.w800),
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
  );

  Widget _cartaoSemana(BuildContext context, Cores c) => _linkCartao(
    context,
    c,
    Icons.calendar_month_rounded,
    tr('Minha semana'),
    s.semana == null ? tr('Escolha em que dia faz cada treino') : tr('Configurada por você · toque para mudar'),
    () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaMinhaSemana(s: s))),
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
                      Flexible(child: Titulo(tr('Monte seu treino'), size: 16)),
                      if (!liberado) ...[const SizedBox(width: 8), Pill(tr('Premium'), icone: Icons.lock_outline_rounded)],
                    ],
                  ),
                  Pequeno(
                    liberado
                        ? tr('Crie o seu primeiro treino com os exercícios do catálogo')
                        : tr('Escolha exercícios, séries, repetições e descanso do seu jeito'),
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
    final info = infoTipo(t), trn = treinoDe(t)!, ult = ultimoFeito(s, t), tp = personalizadoDe(t);
    final minutos = trn.ex.length * 8;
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
                      Flexible(child: Titulo(info.nome, size: 18)),
                      if (sugerido) ...[const SizedBox(width: 8), Pill(tr('hoje'), tom: TomPill.cheio)],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Pequeno(info.sub, muted: true),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    children: [
                      _meta(c, Icons.list_alt_rounded, tr('{0} exercícios', [trn.ex.length])),
                      _meta(c, Icons.timer_outlined, tr('~{0} min', [minutos])),
                      if (ult != null) _meta(c, Icons.history_rounded, fmtData(ult)),
                    ],
                  ),
                ],
              ),
            ),
            if (tp != null)
              IconButton(
                tooltip: tr('Editar treino'),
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
            if (sugerido) Pill(tr('hoje'), tom: TomPill.cheio),
          ],
        ),
        Titulo(info.nome, size: 16),
        Pequeno(t == 'alongamento' ? tr('{0} posições · 10 min', [alongamentos.length]) : info.sub, muted: true),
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
