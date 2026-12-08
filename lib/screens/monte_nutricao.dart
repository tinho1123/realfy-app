import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/plano_nutricao.dart';
import '../logic/prescricao.dart';
import '../models/dia.dart';
import '../servicos/compras.dart';
import '../servicos/nutricao_ia.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/denuncia.dart';
import '../widgets/tema.dart';
import 'coach.dart' show coachUrl;
import 'premium.dart';

/// Abre o "Monte sua nutrição": a venda se ainda não foi liberado, o plano se já foi.
void abrirMonteSuaNutricao(BuildContext context, Diario s, String k) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => s.liberado(produtoMonteSuaNutricao) ? TelaMonteNutricao(s: s, k: k) : TelaVendaMonteNutricao(s: s, k: k),
    ),
  );
}

class TelaVendaMonteNutricao extends StatelessWidget {
  final Diario s;
  final String k;
  const TelaVendaMonteNutricao({super.key, required this.s, required this.k});

  @override
  Widget build(BuildContext context) => TelaVendaAvulsa(
    s: s,
    produto: produtoMonteSuaNutricao,
    icone: Icons.restaurant_menu_rounded,
    subtitulo: 'A IA monta o seu plano alimentar do mês com as suas metas, o seu orçamento e o que você gosta de comer.',
    itens: const [
      (Icons.track_changes_rounded, 'Bate as suas metas', 'Calorias e proteína da sua avaliação; as contas vêm da Tabela TACO.'),
      (Icons.savings_outlined, 'Comida barata e simples', 'Arroz, feijão, ovos, frango e o que couber no seu bolso.'),
      (Icons.swap_horiz_rounded, 'Trocas e lista de compras', 'Para variar sem sair da meta e comprar só o necessário.'),
      (Icons.event_repeat_rounded, '1 plano por mês + 3 ajustes', 'Não gostou de algo? Peça para trocar. Renova todo dia 1º.'),
    ],
    nota: 'Paga uma vez. Gera 1 plano novo por mês, para sempre, nesta conta Google.',
    liberada: (_) => TelaMonteNutricao(s: s, k: k),
  );
}

class TelaMonteNutricao extends StatefulWidget {
  final Diario s;
  final String k;
  const TelaMonteNutricao({super.key, required this.s, required this.k});
  @override
  State<TelaMonteNutricao> createState() => _TelaMonteNutricaoState();
}

class _TelaMonteNutricaoState extends State<TelaMonteNutricao> {
  late final _p = widget.s.prefsNutricao;
  late int _refeicoes = (_p['refeicoes'] as num?)?.toInt() ?? 4;
  late String _orcamento = '${_p['orcamento'] ?? 'apertado'}';
  late final _gosta = TextEditingController(text: '${_p['gosta'] ?? ''}');
  late final _evita = TextEditingController(text: '${_p['evita'] ?? ''}');
  late final _restricoes = TextEditingController(text: '${_p['restricoes'] ?? ''}');
  bool _carregando = false, _formulario = false;

  Diario get s => widget.s;

  @override
  void initState() {
    super.initState();
    _formulario = s.planoNutricao == null;
    _saldo();
  }

  @override
  void dispose() {
    _gosta.dispose();
    _evita.dispose();
    _restricoes.dispose();
    super.dispose();
  }

  void _aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Map<String, dynamic> get _prefs => {
    'refeicoes': _refeicoes,
    'orcamento': _orcamento,
    'gosta': _gosta.text.trim(),
    'evita': _evita.text.trim(),
    'restricoes': _restricoes.text.trim(),
  };

  /// Pergunta ao servidor quantos planos/ajustes restam no mês (não gasta IA).
  Future<void> _saldo() async {
    final cred = s.credencial('nutricao');
    if (cred == null || coachUrl.isEmpty) return;
    try {
      final r = await NutricaoIA.pedir(cred, {'tipo': 'saldo'});
      if (r.restantes != null) s.setRestantesNutricao(r.restantes);
    } catch (_) {}
  }

  Future<void> _pedir({String? ajuste}) async {
    final cred = s.credencial('nutricao'), r = rx, p = s.perfil;
    if (cred == null || r == null || p == null) return;
    s.setPrefsNutricao(_prefs);
    setState(() => _carregando = true);
    try {
      final resp = await NutricaoIA.pedir(cred, {
        'tipo': ajuste == null ? 'gerar' : 'ajustar',
        'metas': metasNutricao(r),
        'perfil': perfilNutricao(p),
        'prefs': _prefs,
        if (ajuste != null) ...{'plano': s.planoNutricao, 'pedido': ajuste},
      });
      if (resp.restantes != null) s.setRestantesNutricao(resp.restantes);
      if (resp.plano != null) {
        s.setPlanoNutricao(resp.plano!);
        if (mounted) setState(() => _formulario = false);
        _aviso(ajuste == null ? 'Plano do mês pronto!' : 'Plano ajustado.');
      }
    } on RespostaNutricaoErro catch (e) {
      if (e.restantes != null) s.setRestantesNutricao(e.restantes);
      _aviso(e.mensagem);
    } catch (e) {
      _aviso(e is String ? e : 'Não consegui montar o plano agora. Tente de novo.');
    }
    if (mounted) setState(() => _carregando = false);
  }

  Future<void> _ajustar() async {
    final pedido = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (_) => const _FolhaAjuste());
    if (pedido != null && pedido.isNotEmpty) await _pedir(ajuste: pedido);
  }

  void _registrar(RefeicaoPlano r) {
    final hora = RegExp(r'^\d{1,2}:\d{2}$').hasMatch(r.horario) ? r.horario.padLeft(5, '0') : agoraHM();
    s.alterar(
      widget.k,
      (d) => d.refeicoes.add(
        Refeicao.deItens(
          id: DateTime.now().microsecondsSinceEpoch.toRadixString(36),
          hora: hora,
          itens: [for (final i in r.itens) i.item.copia()],
          modo: 'plano',
          desc: r.nome,
        ),
      ),
    );
    _aviso('${r.nome} registrado hoje (+${r.total.prot.round()} g de proteína).');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Monte sua nutrição')),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final cred = s.credencial('nutricao');
          final List<Widget> corpo;
          final podeIA = coachUrl.isNotEmpty && cred != null && rx != null;
          if (_carregando) {
            corpo = [
              const SizedBox(height: 40),
              const Center(child: CircularProgressIndicator()),
              const Center(child: Pequeno('Montando o seu plano… pode levar até um minuto.', muted: true)),
            ];
          } else if (!_formulario && s.planoNutricao != null) {
            // O plano salvo abre mesmo sem internet; só gerar e ajustar precisam do servidor.
            corpo = _plano(context, PlanoNutricao.fromJson(s.planoNutricao!), podeIA);
          } else if (coachUrl.isEmpty) {
            corpo = [const Nota('O servidor da IA ainda não foi ligado nesta versão do app.', aviso: true, icone: Icons.cloud_off_rounded)];
          } else if (rx == null) {
            corpo = [const Nota('Faça a avaliação inicial primeiro: é dela que saem as suas metas de calorias e proteína.', aviso: true)];
          } else if (cred == null) {
            corpo = [
              const Nota('Nesta versão de teste, gerar o plano com IA precisa do código de acesso do servidor.', icone: Icons.science_outlined),
              FilledButton.icon(
                onPressed: () => pedirCodigoAcesso(context, s),
                icon: const Icon(Icons.key_rounded),
                label: const Text('Tenho um código de acesso'),
              ),
            ];
          } else {
            corpo = _form(context);
          }
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: espacar(corpo, 14));
        },
      ),
    );
  }

  String? get _saldoTxt {
    final r = s.restantesNutricao;
    if (r == null) return null;
    return 'Neste mês: ${r['gerar']} plano(s) novo(s) e ${r['ajustar']} ajuste(s) restantes.';
  }

  List<Widget> _form(BuildContext context) {
    final r = rx!, metas = metasNutricao(r);
    final podeGerar = (s.restantesNutricao?['gerar'] ?? 1) > 0;
    return [
      Cartao(
        cor: context.cores.accentSoft,
        gap: 4,
        children: [
          const Sobre('Suas metas (da avaliação)'),
          Titulo('${metas['kcal']} kcal · ${metas['prot']} g de proteína', size: 20),
          Pequeno('${metas['objetivo']}. Para mudar as metas, refaça a avaliação no Perfil.', muted: true),
        ],
      ),
      const Secao('Refeições por dia'),
      SegmentedButton<int>(
        segments: [
          for (final n in [3, 4, 5, 6]) ButtonSegment(value: n, label: Text('$n')),
        ],
        selected: {_refeicoes},
        onSelectionChanged: (v) => setState(() => _refeicoes = v.first),
      ),
      const Secao('Orçamento'),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'apertado', label: Text('Apertado')),
          ButtonSegment(value: 'medio', label: Text('Médio')),
          ButtonSegment(value: 'livre', label: Text('Livre')),
        ],
        selected: {_orcamento},
        onSelectionChanged: (v) => setState(() => _orcamento = v.first),
      ),
      TextField(
        controller: _gosta,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'O que você gosta de comer', hintText: 'Ex.: ovos, frango, arroz, banana'),
      ),
      TextField(
        controller: _evita,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'O que você não come', hintText: 'Ex.: peixe, fígado'),
      ),
      TextField(
        controller: _restricoes,
        maxLength: 300,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Restrições ou saúde (opcional)', hintText: 'Ex.: intolerância à lactose, sem panela de pressão'),
      ),
      if (_saldoTxt != null) Pequeno(_saldoTxt!, muted: true),
      FilledButton.icon(
        onPressed: podeGerar ? () => _pedir() : null,
        icon: const Icon(Icons.auto_awesome_rounded),
        label: Text(podeGerar ? 'Gerar meu plano do mês' : 'Plano do mês já gerado (renova dia 1º)'),
      ),
      if (s.planoNutricao != null) TextButton(onPressed: () => setState(() => _formulario = false), child: const Text('Voltar para o meu plano')),
      Pequeno('Tem doença, está grávida ou toma remédio? Confirme o plano com um nutricionista ou médico presencial.', muted: true),
    ];
  }

  List<Widget> _plano(BuildContext context, PlanoNutricao p, bool podeIA) {
    final c = context.cores, r = rx, t = p.total;
    final rest = s.restantesNutricao;
    return [
      Cartao(
        cor: c.accentSoft,
        gap: 6,
        children: [
          Sobre('Plano do mês${s.planoNutricaoEm != null ? ' · gerado em ${fmtData(s.planoNutricaoEm!)}' : ''}'),
          Titulo('${t.kcal.round()} kcal · ${t.prot.round()} g de proteína', size: 20),
          Pequeno('${r != null ? 'Meta: ${r.kcal} kcal · ${r.protMin}–${r.protMax} g. ' : ''}Contas pela Tabela TACO (valores aproximados).', muted: true),
          if (p.resumo.isNotEmpty) Pequeno(p.resumo),
        ],
      ),
      if (p.obs.isNotEmpty) Nota(p.obs, aviso: true),
      for (final ref in p.refeicoes)
        Cartao(
          gap: 8,
          children: [
            Row(
              children: [
                if (ref.horario.isNotEmpty) ...[Pill(ref.horario), const SizedBox(width: 8)],
                Expanded(child: Titulo(ref.nome, size: 16)),
                Text(
                  '${ref.total.prot.round()} g',
                  style: TextStyle(fontWeight: FontWeight.w800, color: c.accentDeep),
                ),
              ],
            ),
            for (final i in ref.itens)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(child: Text(i.item.nome)),
                  const SizedBox(width: 8),
                  Pequeno([if (i.medida.isNotEmpty) i.medida, '${i.item.gramas.round()} g'].join(' · '), muted: true),
                ],
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(onPressed: () => _registrar(ref), icon: const Icon(Icons.add_rounded), label: const Text('Comi isso hoje')),
            ),
          ],
        ),
      if (p.trocas.isNotEmpty) ...[
        const Secao('Trocas equivalentes'),
        Cartao(gap: 6, children: [for (final x in p.trocas) Pequeno('•  $x')]),
      ],
      if (p.listaCompras.isNotEmpty) ...[
        Secao(
          'Lista de compras (7 dias)',
          acao: TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: p.listaComprasTexto));
              _aviso('Lista copiada.');
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copiar'),
          ),
        ),
        Cartao(
          gap: 6,
          children: [
            for (final (item, qtd) in p.listaCompras)
              Row(
                children: [
                  Expanded(child: Text(item)),
                  Pequeno(qtd, muted: true),
                ],
              ),
          ],
        ),
      ],
      if (p.dicas.isNotEmpty) ...[
        const Secao('Dicas'),
        Cartao(gap: 6, children: [for (final x in p.dicas) Pequeno('•  $x')]),
      ],
      if (_saldoTxt != null) Pequeno(_saldoTxt!, muted: true),
      OutlinedButton.icon(
        onPressed: podeIA && (rest?['ajustar'] ?? 1) > 0 ? _ajustar : null,
        icon: const Icon(Icons.tune_rounded),
        label: const Text('Pedir um ajuste'),
      ),
      TextButton.icon(
        onPressed: podeIA ? () => setState(() => _formulario = true) : null,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Gerar um plano novo'),
      ),
      Pequeno('Tem doença, está grávida ou toma remédio? Confirme o plano com um nutricionista ou médico presencial.', muted: true),
      // Regra da Google Play: o conteúdo gerado pela IA pode ser denunciado sem sair do app.
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: c.muted),
          onPressed: () => denunciarRespostaIA(context, credencial: s.credencial('nutricao'), onde: 'nutricao', resposta: jsonEncode(s.planoNutricao)),
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: const Text('Denunciar este plano'),
        ),
      ),
    ];
  }
}

/// Pergunta o que mudar no plano (a folha é dona do campo de texto).
class _FolhaAjuste extends StatefulWidget {
  const _FolhaAjuste();
  @override
  State<_FolhaAjuste> createState() => _FolhaAjusteState();
}

class _FolhaAjusteState extends State<_FolhaAjuste> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: espacar([
        const Titulo('O que quer mudar?', size: 22),
        TextField(
          controller: _ctrl,
          autofocus: true,
          maxLength: 300,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Ex.: troque o peixe do jantar por frango; café da manhã mais rápido'),
        ),
        FilledButton(onPressed: () => Navigator.pop(context, _ctrl.text.trim()), child: const Text('Ajustar o plano')),
      ], 14),
    ),
  );
}
