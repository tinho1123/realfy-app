import 'package:material_ui/material_ui.dart';

import '../servicos/compras.dart';
import '../servicos/nutricao_ia.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import '../l10n/tr.dart';

Map<String, String> get nomesProduto => {
  produtoMonteSeuTreino: tr('Monte seu treino'),
  produtoMonteSuaNutricao: tr('Monte sua nutrição'),
  produtoPremium: 'Realfy Premium',
};

void _aviso(BuildContext context, String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

/// Fluxo de compra usado por todas as telas de venda. Retorna true se liberou.
/// Modo de teste: compra única libera sem cobrar (depois de confirmar); premium pede o código de acesso.
Future<bool> comprarProduto(BuildContext context, Diario s, String produto) async {
  final loja = s.loja, nome = nomesProduto[produto] ?? produto;
  if (!loja.cobrancaReal) {
    if (produto == produtoPremium) return pedirCodigoAcesso(context, s);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Modo de teste')),
        content: Text(tr('A cobrança ainda não está ligada nesta versão do app. Liberar o "{0}" sem cobrar?', [nome])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Liberar'))),
        ],
      ),
    );
    if (ok != true) return false;
  }
  final r = await loja.comprar(produto, conta: s.nuvem?.contaId);
  final erroConta = r.compra != null ? await s.registrarCompra(r.compra!) : null;
  if (context.mounted && (erroConta ?? r.aviso) != null) _aviso(context, erroConta ?? r.aviso!);
  return r.compra != null && erroConta == null;
}

/// Busca na Google Play as compras desta conta. Retorna true se [produto] (ou o premium) ficou liberado.
Future<bool> restaurarCompras(BuildContext context, Diario s, {String? produto}) async {
  final ativas = await s.loja.restaurar();
  if (!context.mounted) return false;
  if (ativas == null) {
    _aviso(context, tr('Não consegui falar com a Google Play agora. Confira a internet e tente de novo.'));
    return false;
  }
  s.sincronizarCompras(ativas);
  await s.vincularCompras();
  if (!context.mounted) return false;
  final ok = produto == null ? ativas.isNotEmpty : s.liberado(produto);
  _aviso(context, ok ? tr('Compras restauradas.') : tr('Nenhuma compra encontrada nesta conta Google.'));
  return ok;
}

/// Pede o código de acesso do servidor (o dono do app usa a IA sem assinatura, para testes).
/// O código só é salvo depois de o servidor confirmar (senão qualquer texto liberaria o premium no celular).
Future<bool> pedirCodigoAcesso(BuildContext context, Diario s, {Future<bool?> Function(String)? conferir}) async {
  final codigo = await showDialog<String>(context: context, builder: (_) => const _DialogoCodigo());
  if (codigo == null || codigo.isEmpty || !context.mounted) return false;
  final ok = await (conferir ?? NutricaoIA.conferirCodigo)(codigo);
  if (!context.mounted) return false;
  if (ok != true) {
    _aviso(context, ok == false ? tr('Código de acesso errado.') : tr('Não consegui conferir o código agora. Confira a internet e tente de novo.'));
    return false;
  }
  s.setCodigoCoach(codigo);
  return true;
}

/// O diálogo é dono do campo de texto (o controlador só é descartado quando a animação de fechar termina).
class _DialogoCodigo extends StatefulWidget {
  const _DialogoCodigo();
  @override
  State<_DialogoCodigo> createState() => _DialogoCodigoState();
}

class _DialogoCodigoState extends State<_DialogoCodigo> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Código de acesso')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('A assinatura ainda não está ligada nesta versão. Se você tem o código de acesso do servidor do Realfy, digite aqui.')),
        const SizedBox(height: 12),
        TextField(
          controller: _ctrl,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(hintText: tr('Código')),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
      FilledButton(onPressed: () => Navigator.pop(context, _ctrl.text.trim()), child: Text(tr('Salvar'))),
    ],
  );
}

Widget _item(IconData i, String t, String sub) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    IconeQuadro(i, tam: 40),
    const SizedBox(width: 12),
    Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Titulo(t, size: 15.5), Pequeno(sub, muted: true)]),
    ),
  ],
);

/// Tela do Realfy Premium (assinatura mensal) com as compras únicas embaixo.
class TelaPremium extends StatefulWidget {
  final Diario s;
  const TelaPremium({super.key, required this.s});
  @override
  State<TelaPremium> createState() => _TelaPremiumState();
}

class _TelaPremiumState extends State<TelaPremium> {
  final _precos = <String, String?>{};
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    for (final p in todosProdutos) {
      widget.s.loja.preco(p).then((v) {
        if (mounted) setState(() => _precos[p] = v);
      });
    }
  }

  Future<void> _rodar(Future<bool> Function() f) async {
    setState(() => _ocupado = true);
    final ok = await f();
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (ok && widget.s.premium) Navigator.pop(context, true);
  }

  String _preco(String p, {String sufixo = ''}) {
    final v = _precos[p];
    if (v != null) return '$v$sufixo';
    return widget.s.loja.cobrancaReal ? tr('Carregando o preço…') : tr('Preço a definir');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, c = context.cores, real = s.loja.cobrancaReal;
    return Scaffold(
      appBar: AppBar(),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          children: espacar([
            Center(
              child: IconeQuadro(Icons.workspace_premium_rounded, tam: 84, fundo: c.accent, cor: c.accentInk),
            ),
            const Center(child: Titulo('Realfy Premium', size: 28)),
            Center(child: Pequeno(tr('Tudo do Realfy com a ajuda da IA. Os registros de treino, comida, sono e peso continuam grátis.'), muted: true)),
            Cartao(
              gap: 16,
              children: [
                _item(Icons.chat_bubble_rounded, tr('Coach de IA'), tr('Tire dúvidas de treino e alimentação com base nos seus registros.')),
                _item(Icons.auto_awesome_rounded, tr('Foto do prato com IA'), tr('A IA reconhece os alimentos e as gramas; você só confere.')),
                _item(Icons.restaurant_menu_rounded, tr('Monte sua nutrição'), tr('Plano alimentar do mês feito pela IA, com trocas e lista de compras.')),
                _item(Icons.edit_note_rounded, tr('Monte seu treino'), tr('Crie os seus treinos com os exercícios do catálogo.')),
              ],
            ),
            if (s.premium)
              Nota(
                s.acessoDono && !s.premiumComprado
                    ? tr('Tudo liberado pelo código de acesso deste celular.')
                    : tr('Sua assinatura Premium está ativa. Para cancelar, use a Google Play > Pagamentos e assinaturas.'),
                icone: Icons.verified_rounded,
              )
            else ...[
              Cartao(
                cor: c.accentSoft,
                gap: 4,
                children: [
                  Sobre(tr('Assinatura mensal')),
                  Titulo(_preco(produtoPremium, sufixo: real ? tr(' por mês') : ''), size: 24),
                  Pequeno(tr('Cobrado todo mês pela Google Play. Cancele quando quiser, sem multa.'), muted: true),
                ],
              ),
              if (!real)
                Nota(
                  tr('Versão de teste: a assinatura ainda não está ligada. Quem tem o código de acesso do servidor usa a IA para testar.'),
                  icone: Icons.science_outlined,
                ),
              FilledButton.icon(
                onPressed: _ocupado ? null : () => _rodar(() => comprarProduto(context, s, produtoPremium)),
                icon: Icon(real ? Icons.workspace_premium_rounded : Icons.key_rounded),
                label: Text(real ? tr('Assinar o Premium') : tr('Tenho um código de acesso')),
              ),
            ],
            Secao(tr('Ou compre só uma parte (pagamento único)')),
            for (final p in [produtoMonteSeuTreino, produtoMonteSuaNutricao])
              Cartao(
                children: [
                  Row(
                    children: [
                      Expanded(child: Titulo(nomesProduto[p]!, size: 16)),
                      if (s.liberado(p)) Pill(tr('liberado'), tom: TomPill.ok, icone: Icons.check_rounded) else Pill(_preco(p)),
                    ],
                  ),
                  Pequeno(
                    p == produtoMonteSeuTreino
                        ? tr('Paga uma vez e monta quantos treinos quiser.')
                        : tr('Paga uma vez e gera 1 plano alimentar por mês com a IA (mais 3 ajustes por mês).'),
                    muted: true,
                  ),
                  if (!s.liberado(p))
                    OutlinedButton(
                      onPressed: _ocupado ? null : () => _rodar(() => comprarProduto(context, s, p)),
                      child: Text(real ? tr('Comprar') : tr('Liberar (teste, sem cobrança)')),
                    ),
                ],
              ),
            if (real)
              TextButton(onPressed: _ocupado ? null : () => _rodar(() => restaurarCompras(context, s)), child: Text(tr('Já comprei: restaurar compras'))),
            Pequeno(tr('Se você comprar uma parte avulsa e depois assinar, a compra avulsa continua valendo mesmo se cancelar a assinatura.'), muted: true),
          ], 16),
        ),
      ),
    );
  }
}

/// Tela de venda de uma compra única, com o atalho para o Premium.
class TelaVendaAvulsa extends StatefulWidget {
  final Diario s;
  final String produto;
  final IconData icone;
  final String subtitulo;
  final List<(IconData, String, String)> itens;
  final String nota;

  /// Abre a tela do produto depois de liberado (troca esta tela por ela).
  final WidgetBuilder liberada;
  const TelaVendaAvulsa({
    super.key,
    required this.s,
    required this.produto,
    required this.icone,
    required this.subtitulo,
    required this.itens,
    required this.nota,
    required this.liberada,
  });
  @override
  State<TelaVendaAvulsa> createState() => _TelaVendaAvulsaState();
}

class _TelaVendaAvulsaState extends State<TelaVendaAvulsa> {
  String? _preco;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    widget.s.loja.preco(widget.produto).then((p) {
      if (mounted) setState(() => _preco = p);
    });
  }

  Future<void> _rodar(Future<bool> Function() f) async {
    setState(() => _ocupado = true);
    final ok = await f();
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (ok && widget.s.liberado(widget.produto)) Navigator.pushReplacement(context, MaterialPageRoute(builder: widget.liberada));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, c = context.cores, real = s.loja.cobrancaReal;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        children: espacar([
          Center(
            child: IconeQuadro(widget.icone, tam: 84, fundo: c.accent, cor: c.accentInk),
          ),
          Center(child: Titulo(nomesProduto[widget.produto]!, size: 28)),
          Center(child: Pequeno(widget.subtitulo, muted: true)),
          Cartao(gap: 16, children: [for (final i in widget.itens) _item(i.$1, i.$2, i.$3)]),
          Cartao(
            cor: c.accentSoft,
            gap: 4,
            children: [
              Sobre(tr('Pagamento único')),
              Titulo(_preco ?? (real ? tr('Carregando o preço…') : tr('Preço a definir')), size: 24),
              Pequeno(widget.nota, muted: true),
            ],
          ),
          if (!real) Nota(tr('Versão de teste: a cobrança ainda não está ligada, então liberar não cobra nada.'), icone: Icons.science_outlined),
          FilledButton.icon(
            onPressed: _ocupado ? null : () => _rodar(() => comprarProduto(context, s, widget.produto)),
            icon: const Icon(Icons.lock_open_rounded),
            label: Text(real ? tr('Comprar') : tr('Liberar (teste, sem cobrança)')),
          ),
          OutlinedButton.icon(
            onPressed: _ocupado
                ? null
                : () => _rodar(() async => await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => TelaPremium(s: s))) == true),
            icon: const Icon(Icons.workspace_premium_rounded),
            label: Text(tr('Ver o Premium (inclui este e o coach de IA)')),
          ),
          if (real)
            TextButton(
              onPressed: _ocupado ? null : () => _rodar(() => restaurarCompras(context, s, produto: widget.produto)),
              child: Text(tr('Já comprei: restaurar compra')),
            ),
        ], 16),
      ),
    );
  }
}
