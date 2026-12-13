import 'package:material_ui/material_ui.dart';

import '../data/alimentos.dart';
import '../logic/nutricao.dart';
import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../models/dia.dart';
import '../servicos/coach_foto.dart';
import '../servicos/fotos.dart';
import '../servicos/open_food_facts.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'coach.dart' show coachUrl;
import 'fotos.dart' show FotoSalva;
import 'premium.dart';
import 'scanner.dart';
import '../l10n/tr.dart';

/// Registrar uma refeição com foto do prato, de dois jeitos (a pessoa escolhe):
/// - "Marcar alimentos": grátis e sem internet. Marca da lista, escolhe a medida, a conta vem da TACO.
/// - "IA analisa a foto": só com o coach ligado. A IA sugere alimentos e gramas; a pessoa revisa antes de salvar.
class TelaRefeicaoFoto extends StatefulWidget {
  final Diario s;
  final String k;

  /// Refeição já salva, para somar outra foto ou corrigir.
  final Refeicao? editar;
  const TelaRefeicaoFoto({super.key, required this.s, required this.k, this.editar});

  @override
  State<TelaRefeicaoFoto> createState() => _TelaRefeicaoFotoState();
}

class _TelaRefeicaoFotoState extends State<TelaRefeicaoFoto> {
  late String _modo = widget.s.modoRefeicao;
  late String _hora = widget.editar?.hora ?? agoraHM();
  late final List<ItemRefeicao> _itens = [for (final i in widget.editar?.itens ?? const <ItemRefeicao>[]) i.copia()];
  late final List<String> _fotos = [...?widget.editar?.fotos];
  final _novas = <String>{}, _apagar = <String>{};
  final _busca = TextEditingController();
  bool _analisando = false, _salvo = false, _verTodos = false;

  bool get _iaOk => CoachFoto.disponivel(widget.s.credencial('foto'));

  @override
  void dispose() {
    // Saiu sem salvar: apaga as fotos tiradas agora.
    if (!_salvo) {
      for (final f in _novas) {
        Fotos.apagar(f);
      }
    }
    _busca.dispose();
    super.dispose();
  }

  // ---------- fotos ----------

  Future<void> _tirarFoto() async {
    final galeria = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(tr('Tirar foto do prato')), onTap: () => Navigator.pop(ctx, false)),
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(tr('Escolher da galeria')), onTap: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );
    if (galeria == null) return;
    final String? lida;
    try {
      lida = await Fotos.capturar(widget.k, 'refeicao', galeria: galeria);
    } catch (_) {
      _aviso(tr('Não consegui abrir a {0}. Confira a permissão do app ou registre sem foto.', [galeria ? tr('galeria') : tr('câmera')]));
      return;
    }
    final nome = lida;
    if (nome == null || !mounted) return;
    setState(() {
      _fotos.add(nome);
      _novas.add(nome);
    });
    if (_modo == 'ia' && _iaOk) await _analisar(nome);
  }

  void _tirarDaLista(String nome) {
    setState(() => _fotos.remove(nome));
    if (_novas.remove(nome)) {
      Fotos.apagar(nome);
    } else {
      _apagar.add(nome);
    }
  }

  Future<void> _analisar(String nome) async {
    final f = await Fotos.arquivo(nome);
    if (f == null) return;
    setState(() => _analisando = true);
    try {
      final itens = await CoachFoto.analisar(f, widget.s.credencial('foto')!);
      if (!mounted) return;
      setState(() => _itens.addAll(itens));
      _aviso(
        itens.isEmpty
            ? tr('A IA não reconheceu alimentos nessa foto. Marque pela lista.')
            : tr('A IA sugeriu {0} alimento(s). Confira as quantidades.', [itens.length]),
      );
    } catch (e) {
      _aviso(e is String ? e : tr('Sem conexão com o coach. Marque os alimentos pela lista.'));
    }
    if (mounted) setState(() => _analisando = false);
  }

  void _aviso(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  // ---------- alimentos ----------

  Future<void> _adicionar(Alimento a) async {
    final item = await escolherQuantidade(context, a);
    if (item != null && mounted) {
      setState(() => _itens.add(item));
      _busca.clear();
    }
  }

  Future<void> _editarItem(int i) async {
    final it = _itens[i];
    final a = Alimentos.porId(it.alimentoId) ?? Alimento(id: it.alimentoId, nome: it.nome, fonte: it.fonte, por100: it.por100);
    final novo = await escolherQuantidade(context, a, atual: it);
    if (novo != null && mounted) setState(() => _itens[i] = novo);
  }

  Future<void> _codigoDeBarras() async {
    final codigo = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const TelaScanner()));
    if (codigo == null || !mounted) return;
    setState(() => _analisando = true);
    try {
      final a = await OpenFoodFacts.buscar(codigo);
      if (!mounted) return;
      setState(() => _analisando = false);
      if (a == null) {
        _aviso(tr('Produto {0} não encontrado no Open Food Facts. Procure pelo nome na lista.', [codigo]));
      } else {
        await _adicionar(a);
      }
    } catch (e) {
      if (mounted) setState(() => _analisando = false);
      _aviso(e is String ? e : tr('Sem internet para buscar o código de barras. Procure pelo nome na lista.'));
    }
  }

  void _salvar() {
    if (_itens.isEmpty) {
      _aviso(tr('Marque pelo menos um alimento.'));
      return;
    }
    final id = widget.editar?.id ?? DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final r = Refeicao.deItens(id: id, hora: _hora, itens: _itens, fotos: _fotos, modo: _modo);
    widget.s.alterar(widget.k, (d) {
      d.refeicoes.removeWhere((x) => x.id == id);
      d.refeicoes.add(r);
    });
    for (final f in _apagar) {
      Fotos.apagar(f);
    }
    _salvo = true;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    final usos = usosAlimentos(widget.s.dias, widget.k);
    final q = _busca.text.trim();
    final lista = q.isEmpty ? Alimentos.rapidos(usos) : Alimentos.buscar(q);
    final mostrar = (q.isEmpty && !_verTodos) ? lista.take(8).toList() : lista;
    final refeicao = somaItens(_itens);
    final outras = widget.s
        .dia(widget.k)
        .refeicoes
        .where((m) => m.id != widget.editar?.id)
        .fold(Macros.zero, (a, m) => a + Macros(m.kcal ?? 0, m.prot.toDouble(), m.carb ?? 0, m.gord ?? 0));
    final dia = outras + refeicao;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editar == null ? tr('Refeição com foto') : tr('Editar refeição'), style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
              if (t != null) setState(() => _hora = '${pad(t.hour)}:${pad(t.minute)}');
            },
            icon: const Icon(Icons.schedule_rounded),
            label: Text(_hora),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: _analisando ? null : _salvar,
            child: Text(_itens.isEmpty ? tr('Salvar refeição') : tr('Salvar · {0} g de proteína · {1} kcal', [refeicao.prot.round(), refeicao.kcal.round()])),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: espacar([
          Segmentos<String>(
            opcoes: [('lista', tr('Marcar alimentos')), ('ia', tr('IA analisa a foto'))],
            valor: _modo,
            onChanged: (m) {
              setState(() => _modo = m);
              widget.s.setModoRefeicao(m);
            },
          ),
          if (_modo == 'lista')
            Pequeno(
              tr('Grátis e funciona sem internet. Tire a foto (opcional), marque o que tem no prato e escolha a medida. A conta vem da tabela TACO.'),
              muted: true,
            )
          else if (_iaOk)
            Nota(
              tr('Tire a foto e a IA sugere os alimentos e as gramas. Ela erra às vezes: confira e corrija antes de salvar.'),
              icone: Icons.auto_awesome_rounded,
            )
          else if (coachUrl.isEmpty)
            Nota(
              tr(
                'A análise por IA precisa do coach ligado, e ele ainda não foi ligado nesta versão do app. Por enquanto, use "Marcar alimentos": é grátis e funciona sem internet.',
              ),
              aviso: true,
              icone: Icons.cloud_off_rounded,
            )
          else ...[
            Nota(
              tr('A foto com IA faz parte do Realfy Premium. "Marcar alimentos" continua grátis e funciona sem internet.'),
              icone: Icons.workspace_premium_rounded,
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => TelaPremium(s: widget.s)));
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.workspace_premium_rounded),
              label: Text(tr('Conhecer o Premium')),
            ),
          ],

          // Fotos do prato
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in _fotos)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Stack(
                      children: [
                        SizedBox(width: 96, child: FotoSalva(nome: f, altura: 96)),
                        Positioned(
                          right: 2,
                          top: 2,
                          child: IconButton.filledTonal(
                            visualDensity: VisualDensity.compact,
                            iconSize: 16,
                            tooltip: tr('Tirar foto'),
                            onPressed: () => _tirarDaLista(f),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ),
                        if (_modo == 'ia' && _iaOk)
                          Positioned(
                            left: 2,
                            bottom: 2,
                            child: IconButton.filledTonal(
                              visualDensity: VisualDensity.compact,
                              iconSize: 16,
                              tooltip: tr('Analisar com IA'),
                              onPressed: _analisando ? null : () => _analisar(f),
                              icon: const Icon(Icons.auto_awesome_rounded),
                            ),
                          ),
                      ],
                    ),
                  ),
                if (Fotos.disponivel)
                  SizedBox(
                    width: 96,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _analisando ? null : _tirarFoto,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.add_a_photo_outlined),
                          const SizedBox(height: 4),
                          Text(_fotos.isEmpty ? tr('Foto') : tr('Outra foto'), style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_analisando) const LinearProgressIndicator(),

          // Alimentos marcados
          if (_itens.isNotEmpty)
            Cartao(
              padding: const EdgeInsets.symmetric(vertical: 6),
              gap: 0,
              children: [
                for (var i = 0; i < _itens.length; i++)
                  ListTile(
                    onTap: () => _editarItem(i),
                    title: Text(_itens[i].nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${_itens[i].quantidadeTxt}${_itens[i].fonte.startsWith('IA') ? tr(' · estimativa da IA') : ''}',
                      style: TextStyle(color: _itens[i].fonte.startsWith('IA') ? c.warn : null),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_itens[i].total.prot.round()} g',
                          style: TextStyle(fontWeight: FontWeight.w800, color: c.accentDeep),
                        ),
                        IconButton(
                          tooltip: tr('Remover'),
                          onPressed: () => setState(() => _itens.removeAt(i)),
                          icon: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

          // Totais e metas
          Cartao(
            gap: 10,
            children: [
              Row(
                children: [
                  Expanded(child: Sobre(tr('Esta refeição'))),
                  Text('${refeicao.kcal.round()} kcal', style: const TextStyle(fontWeight: FontWeight.w800)),
                ],
              ),
              Linha3Macros(refeicao),
              const Divider(height: 8),
              BarraMeta(titulo: faltaProteina(dia.prot, protMin), valor: dia.prot, meta: protMin.toDouble(), unidade: 'g'),
              if (rx != null) BarraMeta(titulo: faltaKcal(dia.kcal, rx!.kcal), valor: dia.kcal, meta: rx!.kcal.toDouble(), unidade: 'kcal'),
              Pequeno(tr('Contando com o que você já registrou hoje.'), muted: true),
            ],
          ),

          // Adicionar alimento
          Secao(
            tr('Adicionar alimento'),
            acao: TextButton.icon(
              onPressed: _analisando ? null : _codigoDeBarras,
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: Text(tr('Código de barras')),
            ),
          ),
          TextField(
            controller: _busca,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search_rounded),
              hintText: tr('Buscar na tabela TACO (ex.: feijão, macarrão)'),
              suffixIcon: q.isEmpty ? null : IconButton(onPressed: () => setState(_busca.clear), icon: const Icon(Icons.close_rounded)),
            ),
          ),
          if (q.isNotEmpty && lista.isEmpty) Pequeno(tr('Nada encontrado. Tente outra palavra, como "frango" ou "pão".'), muted: true),
          Cartao(
            padding: const EdgeInsets.symmetric(vertical: 4),
            gap: 0,
            children: [
              for (final a in mostrar)
                ListTile(
                  dense: true,
                  onTap: () => _adicionar(a),
                  leading: Icon(Icons.add_circle_outline_rounded, color: c.accent),
                  title: Text(a.nome, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
                  subtitle: Text(
                    tr('{0} g prot · {1} kcal em 100 g{2}', [
                      a.por100.prot.toStringAsFixed(1).dec,
                      a.por100.kcal.round(),
                      a.medidas.isNotEmpty ? ' · ${a.medidas.first.nome}' : '',
                    ]),
                  ),
                ),
              if (q.isEmpty)
                TextButton(
                  onPressed: () => setState(() => _verTodos = !_verTodos),
                  child: Text(_verTodos ? tr('Mostrar menos') : tr('Ver todos os {0} da lista rápida', [lista.length])),
                ),
            ],
          ),
          Pequeno(
            tr('Valores: Tabela TACO (Unicamp), leite pela USDA, industrializados pelo Open Food Facts. Medidas caseiras são médias; com balança, use gramas.'),
            muted: true,
          ),
        ], 14),
      ),
    );
  }
}

/// Linha com proteína, carboidrato e gordura.
class Linha3Macros extends StatelessWidget {
  final Macros m;
  const Linha3Macros(this.m, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (t, v) in [(tr('Proteína'), m.prot), (tr('Carboidrato'), m.carb), (tr('Gordura'), m.gord)])
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${v.round()} g', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              Pequeno(t, muted: true),
            ],
          ),
        ),
    ],
  );
}

/// Barra que compara o total do dia com a meta: "Faltam 42 g de proteína".
class BarraMeta extends StatelessWidget {
  final String titulo, unidade;
  final double valor, meta;
  const BarraMeta({super.key, required this.titulo, required this.valor, required this.meta, required this.unidade});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          Pequeno('${valor.round()} / ${meta.round()} $unidade', muted: true),
        ],
      ),
      Barra(meta <= 0 ? 0 : valor / meta),
    ],
  );
}

/// Escolher quanto comeu de um alimento: medida caseira (concha, unidade, colher...) ou gramas.
Future<ItemRefeicao?> escolherQuantidade(BuildContext context, Alimento a, {ItemRefeicao? atual}) {
  final medidas = a.medidas;
  String? medida = atual != null ? atual.medida : (medidas.isNotEmpty ? medidas.first.nome : null);
  if (medida != null && medidas.every((m) => m.nome != medida)) medida = null;
  var qtd = atual?.qtd ?? 1.0;
  final gramasCtl = TextEditingController(text: atual != null ? '${atual.gramas.round()}' : '100');

  return showModalBottomSheet<ItemRefeicao>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final c = ctx.cores;
        final m = medidas.where((x) => x.nome == medida).firstOrNull;
        final gramas = m != null ? m.gramas * qtd : (num_(gramasCtl.text)?.toDouble() ?? 0);
        final t = a.por100.vezes(gramas / 100);
        return Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: espacar([
              Titulo(a.nome, size: 21),
              Pequeno(tr('Fonte: {0}{1}', [a.fonte, a.base != null && a.base != a.nome ? ' · ${a.base}' : '']), muted: true),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in medidas)
                    ChoiceChip(label: Text('${x.nome} (${x.gramas.round()} g)'), selected: medida == x.nome, onSelected: (_) => set(() => medida = x.nome)),
                  ChoiceChip(label: Text(tr('gramas')), selected: medida == null, onSelected: (_) => set(() => medida = null)),
                ],
              ),
              if (m != null)
                Row(
                  children: [
                    IconButton.filledTonal(onPressed: qtd > .5 ? () => set(() => qtd -= .5) : null, icon: const Icon(Icons.remove_rounded)),
                    Expanded(
                      child: Text(
                        '${fmtQtd(qtd)} × ${m.nome}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton.filledTonal(onPressed: () => set(() => qtd += .5), icon: const Icon(Icons.add_rounded)),
                  ],
                )
              else
                TextField(
                  controller: gramasCtl,
                  autofocus: true,
                  keyboardType: tecladoDecimal,
                  onChanged: (_) => set(() {}),
                  decoration: InputDecoration(labelText: tr('Quantidade'), suffixText: 'g'),
                ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  tr('{0} g = {1} g de proteína · {2} kcal · {3} g carbo · {4} g gordura', [
                    gramas.round(),
                    t.prot.toStringAsFixed(1).dec,
                    t.kcal.round(),
                    t.carb.round(),
                    t.gord.round(),
                  ]),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              FilledButton(
                onPressed: gramas <= 0
                    ? null
                    : () => Navigator.pop(
                        ctx,
                        ItemRefeicao(
                          alimentoId: a.id,
                          nome: a.nome,
                          fonte: a.fonte,
                          por100: a.por100,
                          gramas: gramas,
                          medida: m?.nome,
                          qtd: m != null ? qtd : null,
                        ),
                      ),
                child: Text(atual == null ? tr('Adicionar') : tr('Atualizar')),
              ),
            ], 12),
          ),
        );
      },
    ),
  );
}
