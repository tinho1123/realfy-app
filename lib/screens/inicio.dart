import 'package:material_ui/material_ui.dart';

import '../logic/agua.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'lembretes.dart';
import 'perfil.dart';
import 'registrar_refeicao.dart';
import 'treino.dart';
import '../l10n/tr.dart';

/// Aba Hoje: o próximo passo em destaque e a lista curta do dia, cada item com um toque.
class TelaInicio extends StatelessWidget {
  final Diario s;
  final String k;
  final void Function(int aba) irPara;
  const TelaInicio({super.key, required this.s, required this.k, required this.irPara});

  String _saudacao() {
    final h = DateTime.now().hour;
    return h < 12 ? tr('Bom dia') : (h < 18 ? tr('Boa tarde') : tr('Boa noite'));
  }

  void _maisAgua() => s.alterar(k, (d) => d.aguaMl = (d.aguaMl + copoMl).clamp(0, 10000));

  Future<void> _registrarSono(BuildContext context) async {
    final d = s.dia(k);
    TimeOfDay? ini(String? v) {
      final m = hm2min(v);
      return m == null ? null : TimeOfDay(hour: m ~/ 60, minute: m % 60);
    }

    final deitou = await showTimePicker(
      context: context,
      helpText: tr('Que horas você deitou ontem?'),
      initialTime: ini(d.deitou) ?? const TimeOfDay(hour: 23, minute: 0),
    );
    if (deitou == null || !context.mounted) return;
    final acordou = await showTimePicker(context: context, helpText: tr('Que horas você acordou hoje?'), initialTime: ini(d.acordou) ?? TimeOfDay.now());
    if (acordou == null) return;
    s.alterar(k, (x) {
      x.deitou = '${pad(deitou.hour)}:${pad(deitou.minute)}';
      x.acordou = '${pad(acordou.hour)}:${pad(acordou.minute)}';
    });
  }

  Future<void> _registrarPeso(BuildContext context) async {
    final ctrl = TextEditingController(text: s.dia(k).pesoKg != null ? fmtKg(s.dia(k).pesoKg) : '');
    final kg = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Peso de hoje')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: tecladoDecimal,
              decoration: InputDecoration(hintText: tr('Ex.: 79,4'), suffixText: 'kg'),
            ),
            const SizedBox(height: 10),
            Pequeno(tr('Em jejum, ao acordar, depois do banheiro. O gráfico fica em Progresso.'), muted: true),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancelar'))),
          FilledButton(
            onPressed: () {
              final v = num_(ctrl.text);
              if (v != null && v > 40 && v < 200) Navigator.pop(ctx, v);
            },
            child: Text(tr('Salvar')),
          ),
        ],
      ),
    );
    if (kg == null) return;
    s.alterar(k, (x) {
      x.pesoKg = kg;
      x.pesoJejum = true;
    });
  }

  void _abrirLembretes(BuildContext context) {
    s.marcarPasso('lembretes');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: Text(tr('Lembretes'), style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: ListenableBuilder(
            listenable: s,
            builder: (_, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              children: [CartaoLembretes(s: s)],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, d = s.dia(k), tipo = tipoDo(s.dias, k), p = d.proteina;
    final temTreino = tipo != 'descanso', treinoFeito = d.status == 'feito';
    final ml = d.aguaMl, meta = metaAguaDia(s.dias, k), copos = (meta / copoMl).ceil(), coposFeitos = ml ~/ copoMl;
    final segunda = diaSemana(k) == 1;
    final itens = <bool>[if (temTreino) treinoFeito, p >= protMin, ml >= meta, d.sonoHoras != null, if (segunda) d.pesoKg != null];
    final feitos = itens.where((x) => x).length;
    final passos = _primeirosPassos(context, c);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
      children: espacar([
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fmtDiaLongo(k),
                    style: TextStyle(fontSize: 13.5, color: c.muted, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Titulo('${_saudacao()}, ${s.primeiroNome.isEmpty ? 'atleta' : s.primeiroNome}!', size: 26),
                ],
              ),
            ),
            Semantics(
              button: true,
              label: tr('Perfil, lembretes e Premium'),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaPerfil(s: s))),
                child: CircleAvatar(
                  radius: 23,
                  backgroundColor: c.accentSoft,
                  child: Text(
                    s.primeiroNome.isEmpty ? '?' : s.primeiroNome[0].toUpperCase(),
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.accentDeep),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (rx?.liberacao == true)
          Nota(
            tr('Pela sua avaliação de saúde, passe por um médico antes de treinar pesado. Até lá, o treino fica no nível mais leve.'),
            aviso: true,
            icone: Icons.medical_services_outlined,
          ),
        ?passos,
        _proximoPasso(context, temTreino && !treinoFeito, p, ml, meta, d.sonoHoras == null),
        Secao(tr('Seu dia · {0} de {1} feitos', [feitos, itens.length])),
        if (temTreino)
          _ItemDia(
            icone: infoTipo(tipo).icone,
            titulo: infoTipo(tipo).nome,
            sub: treinoFeito
                ? tr('Concluído{0}', [
                    d.fim != null ? tr(' às {0}', [d.fim]) : '',
                  ])
                : (d.status == 'comecou' ? tr('Começou às {0}', [d.inicio ?? '--:--']) : infoTipo(tipo).sub),
            feito: treinoFeito,
            acao: treinoFeito ? null : (d.status == 'comecou' ? tr('Continuar') : tr('Começar')),
            onTap: () => abrirTreino(context, s, k, tipo),
          ),
        _ItemDia(
          icone: Icons.egg_alt_outlined,
          titulo: tr('Proteína {0} de {1} g', [p, protMin]),
          progresso: p / protMin,
          feito: p >= protMin,
          acao: tr('+ Refeição'),
          onTap: () => abrirRegistroRefeicao(context, s, k),
        ),
        _ItemDia(
          icone: Icons.water_drop_outlined,
          titulo: tr('Água {0} de {1} copos', [coposFeitos, copos]),
          progresso: ml / meta,
          feito: ml >= meta,
          acao: tr('+1 copo'),
          onTap: _maisAgua,
        ),
        _ItemDia(
          icone: Icons.bedtime_outlined,
          titulo: tr('Sono'),
          sub: d.sonoHoras != null ? tr('{0} esta noite · toque para corrigir', [fmtH(d.sonoHoras)]) : tr('Registre ao acordar'),
          feito: d.sonoHoras != null,
          acao: d.sonoHoras != null ? null : tr('Registrar'),
          onTap: () => _registrarSono(context),
        ),
        if (segunda)
          _ItemDia(
            icone: Icons.monitor_weight_outlined,
            titulo: tr('Peso de segunda'),
            sub: d.pesoKg != null ? tr('{0} kg · toque para corrigir', [fmtKg(d.pesoKg)]) : tr('Em jejum, ao acordar'),
            feito: d.pesoKg != null,
            acao: d.pesoKg != null ? null : tr('Registrar'),
            onTap: () => _registrarPeso(context),
          ),
      ], 14),
    );
  }

  /// A ação mais importante agora, em destaque.
  Widget _proximoPasso(BuildContext context, bool treinoPendente, int p, int ml, int meta, bool semSono) {
    if (treinoPendente) return cartaoTreinoHoje(context, s, k, rotulo: tr('Agora'));
    if (semSono && DateTime.now().hour < 12) {
      return CartaoDestaque(
        rotulo: tr('Próximo passo'),
        titulo: tr('Registrar o sono'),
        sub: tr('Leva 10 segundos: que horas deitou e acordou.'),
        icone: Icons.bedtime_rounded,
        botao: tr('Registrar sono'),
        iconeBotao: Icons.bedtime_outlined,
        onPressed: () => _registrarSono(context),
      );
    }
    if (p < protMin) {
      return CartaoDestaque(
        rotulo: tr('Próximo passo'),
        titulo: tr('Bater a proteína'),
        sub: tr('Faltam {0} g. Ideia: 3 ovos = 18 g, 150 g de frango = 42 g.', [protMin - p]),
        icone: Icons.egg_alt_rounded,
        botao: tr('Registrar refeição'),
        iconeBotao: Icons.add_rounded,
        onPressed: () => abrirRegistroRefeicao(context, s, k),
      );
    }
    if (ml < meta) {
      final falta = ((meta - ml) / copoMl).ceil();
      return CartaoDestaque(
        rotulo: tr('Próximo passo'),
        titulo: tr('Beber água'),
        sub: tr('Faltam {0} {1} de 250 ml para a meta de hoje.', [falta, falta == 1 ? tr('copo') : tr('copos')]),
        icone: Icons.water_drop_rounded,
        botao: tr('+1 copo'),
        iconeBotao: Icons.local_drink_outlined,
        onPressed: _maisAgua,
      );
    }
    return CartaoDestaque(
      rotulo: tr('Tudo certo'),
      titulo: tr('Dia completo!'),
      sub: tr('Agora é descansar. Dormir bem também faz o músculo crescer.'),
      icone: Icons.emoji_events_rounded,
      apagado: true,
    );
  }

  /// Guia dos primeiros dias: some quando os 3 passos forem feitos ou a pessoa dispensar.
  Widget? _primeirosPassos(BuildContext context, Cores c) {
    if (s.passos.contains('dispensado')) return null;
    final treinou = s.dias.values.any((d) => d.status == 'feito');
    final comeu = s.dias.values.any((d) => d.refeicoes.isNotEmpty);
    final lembrou = s.passos.contains('lembretes');
    if (treinou && comeu && lembrou) return null;
    Widget passo(int n, bool ok, String t, String sub, VoidCallback onTap) => ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: ok ? null : onTap,
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: ok ? c.accent : c.accentSoft,
        child: ok
            ? Icon(Icons.check_rounded, size: 18, color: c.accentInk)
            : Text(
                '$n',
                style: TextStyle(fontWeight: FontWeight.w800, color: c.accentDeep),
              ),
      ),
      title: Text(
        t,
        style: TextStyle(fontWeight: FontWeight.w700, decoration: ok ? TextDecoration.lineThrough : null),
      ),
      subtitle: Text(sub),
    );
    return Cartao(
      gap: 4,
      children: [
        Row(
          children: [
            Expanded(child: Titulo(tr('Seus primeiros passos'), size: 17)),
            TextButton(onPressed: () => s.marcarPasso('dispensado'), child: Text(tr('Dispensar'))),
          ],
        ),
        passo(1, treinou, tr('Fazer o primeiro treino'), tr('O app calcula a sua carga no caminho'), () => abrirTreino(context, s, k, _primeiroTreino())),
        passo(2, comeu, tr('Registrar uma refeição'), tr('Foto, toque rápido ou escrevendo'), () => abrirRegistroRefeicao(context, s, k)),
        passo(3, lembrou, tr('Conferir os lembretes'), tr('Treino, água e hora de dormir'), () => _abrirLembretes(context)),
      ],
    );
  }

  /// Treino de hoje, ou o primeiro treino de musculação da semana se hoje for descanso ou cardio.
  String _primeiroTreino() {
    final t = tipoDo(s.dias, k);
    if (isMusc(t)) return t;
    return semanaPadrao.values.firstWhere(isMusc, orElse: () => 'A');
  }
}

/// Uma linha do "Seu dia": ícone, texto, barra opcional e um botão de ação rápida.
class _ItemDia extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String? sub, acao;
  final double? progresso;
  final bool feito;
  final VoidCallback onTap;
  const _ItemDia({required this.icone, required this.titulo, this.sub, this.acao, this.progresso, required this.feito, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Cartao(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            IconeQuadro(feito ? Icons.check_rounded : icone, fundo: feito ? c.accent : null, cor: feito ? c.accentInk : null),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Titulo(titulo, size: 16),
                  if (sub != null) Pequeno(sub!, muted: true),
                  if (progresso != null) ...[const SizedBox(height: 6), Barra(progresso!.clamp(0, 1).toDouble(), altura: 6)],
                ],
              ),
            ),
            if (acao != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: c.accentSoft, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  acao!,
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.accentDeep, fontSize: 13),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
