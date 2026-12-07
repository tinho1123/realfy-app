import 'package:material_ui/material_ui.dart';

import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../models/treino_personalizado.dart';
import '../servicos/compras.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'catalogo.dart';
import 'sessao_treino.dart' show segundosDe;

/// Máximo de exercícios em um treino montado (treino longo demais perde qualidade).
const maxExerciciosTreino = 12;

/// Abre o "Monte seu treino": a tela de venda se ainda não foi comprado, o editor se já foi.
void abrirMonteSeuTreino(BuildContext context, Diario s, String k, {TreinoPersonalizado? editar}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => s.liberado(produtoMonteSeuTreino) ? TelaEditorTreino(s: s, k: k, editar: editar) : TelaVendaMonteTreino(s: s, k: k),
    ),
  );
}

/// Tela de venda do "Monte seu treino" (pagamento único).
class TelaVendaMonteTreino extends StatefulWidget {
  final Diario s;
  final String k;
  const TelaVendaMonteTreino({super.key, required this.s, required this.k});
  @override
  State<TelaVendaMonteTreino> createState() => _TelaVendaMonteTreinoState();
}

class _TelaVendaMonteTreinoState extends State<TelaVendaMonteTreino> {
  String? _preco;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    widget.s.loja.preco(produtoMonteSeuTreino).then((p) {
      if (mounted) setState(() => _preco = p);
    });
  }

  Future<void> _comprar() async {
    final loja = widget.s.loja;
    if (!loja.cobrancaReal) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Modo de teste'),
          content: const Text('A cobrança ainda não está ligada nesta versão do app. Liberar o "Monte seu treino" sem cobrar?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Liberar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _ocupado = true);
    final comprou = await loja.comprar(produtoMonteSeuTreino);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (!comprou) return;
    widget.s.registrarCompra(produtoMonteSeuTreino);
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => TelaEditorTreino(s: widget.s, k: widget.k),
      ),
    );
  }

  Future<void> _restaurar() async {
    setState(() => _ocupado = true);
    final ps = await widget.s.loja.restaurar();
    if (!mounted) return;
    setState(() => _ocupado = false);
    for (final p in ps) {
      widget.s.registrarCompra(p);
    }
    final ok = ps.contains(produtoMonteSeuTreino);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok ? 'Compra restaurada.' : 'Nenhuma compra encontrada nesta conta.')));
    if (ok) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TelaEditorTreino(s: widget.s, k: widget.k),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, real = widget.s.loja.cobrancaReal;
    Widget item(IconData i, String t, String sub) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconeQuadro(i, tam: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Titulo(t, size: 15.5), Pequeno(sub, muted: true)]),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        children: espacar([
          Center(
            child: IconeQuadro(Icons.edit_note_rounded, tam: 84, fundo: c.accent, cor: c.accentInk),
          ),
          const Center(child: Titulo('Monte seu treino', size: 28)),
          const Center(child: Pequeno('Crie os seus próprios treinos com os exercícios do catálogo e use no passo a passo do Realfy.', muted: true)),
          Cartao(
            gap: 16,
            children: [
              item(
                Icons.menu_book_rounded,
                'Escolha entre os exercícios do catálogo',
                'Busca por nome, músculo ou equipamento, com o "como fazer" de cada um.',
              ),
              item(Icons.tune_rounded, 'Você define séries, repetições e descanso', 'Em cada exercício, e muda a ordem quando quiser.'),
              item(Icons.calendar_month_rounded, 'Coloque na sua semana', 'Escolha em que dia entra cada treino; os lembretes seguem a sua semana.'),
              item(Icons.show_chart_rounded, 'Cargas e recordes continuam', 'O histórico de cada exercício é o mesmo dos treinos do plano.'),
            ],
          ),
          Cartao(
            cor: c.accentSoft,
            gap: 4,
            children: [
              const Sobre('Pagamento único'),
              Titulo(_preco ?? (real ? 'Carregando o preço…' : 'Preço a definir'), size: 24),
              const Pequeno('Paga uma vez e fica liberado neste app. Sem mensalidade.', muted: true),
            ],
          ),
          if (!real) const Nota('Versão de teste: a cobrança ainda não está ligada, então liberar não cobra nada.', icone: Icons.science_outlined),
          FilledButton.icon(
            onPressed: _ocupado ? null : _comprar,
            icon: const Icon(Icons.lock_open_rounded),
            label: Text(real ? 'Comprar' : 'Liberar (teste, sem cobrança)'),
          ),
          if (real) TextButton(onPressed: _ocupado ? null : _restaurar, child: const Text('Já comprei: restaurar compra')),
        ], 16),
      ),
    );
  }
}

/// Editor de um treino montado pela pessoa.
class TelaEditorTreino extends StatefulWidget {
  final Diario s;
  final String k;
  final TreinoPersonalizado? editar;
  const TelaEditorTreino({super.key, required this.s, required this.k, this.editar});
  @override
  State<TelaEditorTreino> createState() => _TelaEditorTreinoState();
}

class _TelaEditorTreinoState extends State<TelaEditorTreino> {
  late final TreinoPersonalizado t =
      widget.editar?.copia() ?? TreinoPersonalizado(id: widget.s.novoIdTreino(), nome: 'Meu treino ${widget.s.treinos.length + 1}', itens: []);
  late final _nome = TextEditingController(text: t.nome);
  bool _mudou = false;

  bool get _novo => widget.editar == null;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _alterar(VoidCallback fn) => setState(() {
    fn();
    _mudou = true;
  });

  /// Valores iniciais de um exercício novo: os da avaliação (objetivo/experiência) ou do plano.
  ItemTreino _padrao(String id) {
    final (e, v) = acharVariante(id)!;
    final p = rx, r = v.tempo || p == null ? (v.r ?? e.r) : [p.repMin, p.repMax];
    return ItemTreino(variante: id, series: p?.series ?? 3, repMin: r[0], repMax: r[1], descansoSeg: p?.descansoSeg ?? segundosDe(e.d));
  }

  Future<void> _adicionar() async {
    if (t.itens.length >= maxExerciciosTreino) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Máximo de $maxExerciciosTreino exercícios por treino.')));
      return;
    }
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => TelaCatalogo(s: widget.s, k: widget.k, escolher: true, jaEscolhidos: {for (final i in t.itens) i.variante}),
      ),
    );
    if (id != null) _alterar(() => t.itens.add(_padrao(id)));
  }

  void _salvar() {
    if (t.itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Adicione pelo menos 1 exercício.')));
      return;
    }
    t.nome = _nome.text.trim().isEmpty ? 'Meu treino' : _nome.text.trim();
    widget.s.salvarTreino(t);
    _mudou = false;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('"${t.nome}" salvo. Coloque na sua semana em Treino > Minha semana.')));
  }

  Future<void> _apagar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar treino?'),
        content: Text('"${t.nome}" sai da lista e da sua semana. As séries e cargas que você já fez continuam no histórico.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Apagar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    widget.s.apagarTreino(t.id);
    _mudou = false;
    Navigator.pop(context);
  }

  Future<bool> _descartar() async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Sair sem salvar?'),
          content: const Text('As mudanças neste treino serão perdidas.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Continuar editando')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sair')),
          ],
        ),
      ) ==
      true;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_mudou,
      onPopInvokedWithResult: (pop, _) async {
        if (pop) return;
        if (await _descartar() && context.mounted) {
          _mudou = false;
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_novo ? 'Novo treino' : 'Editar treino', style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            if (!_novo) IconButton(tooltip: 'Apagar treino', icon: const Icon(Icons.delete_outline_rounded), onPressed: _apagar),
            TextButton(onPressed: _salvar, child: const Text('Salvar')),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(onPressed: _adicionar, icon: const Icon(Icons.add_rounded), label: const Text('Exercício')),
        body: ReorderableListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: espacar([
              TextField(
                controller: _nome,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 30,
                decoration: const InputDecoration(labelText: 'Nome do treino', hintText: 'Ex.: Peito e tríceps'),
                onChanged: (_) => _mudou = true,
              ),
              if (t.itens.isEmpty)
                const Nota('Toque em "+ Exercício" para escolher no catálogo. Depois ajuste séries, repetições e descanso de cada um.')
              else
                Pequeno(
                  '${t.itens.length} ${t.itens.length == 1 ? 'exercício' : 'exercícios'} · segure e arraste para mudar a ordem · ~${_minutos()} min',
                  muted: true,
                ),
              const SizedBox(height: 2),
            ], 10),
          ),
          itemCount: t.itens.length,
          onReorderItem: (a, b) => _alterar(() => t.itens.insert(b, t.itens.removeAt(a))),
          itemBuilder: (context, i) => Padding(key: ValueKey(t.itens[i].variante), padding: const EdgeInsets.only(bottom: 10), child: _item(context, i)),
        ),
      ),
    );
  }

  /// Duração estimada: ~40 s por série + descanso entre as séries.
  int _minutos() => (t.itens.fold<int>(0, (a, i) => a + i.series * 40 + (i.series - 1) * i.descansoSeg) / 60 + t.itens.length * 1.5).round();

  Widget _item(BuildContext context, int i) {
    final c = context.cores, it = t.itens[i], a = acharVariante(it.variante);
    if (a == null) {
      return Cartao(
        children: [
          LinhaEntre(
            const Pequeno('Exercício não encontrado no catálogo', muted: true),
            IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => _alterar(() => t.itens.removeAt(i))),
          ),
        ],
      );
    }
    final v = a.$2, un = v.tempo ? ' s' : '';
    final reps = <(int, int)>{
      if (v.tempo) ...[(20, 30), (30, 45), (45, 60)] else ...[(5, 8), (6, 10), (8, 12), (10, 15), (12, 15), (15, 20)],
      (it.repMin, it.repMax),
    }.toList()..sort((x, y) => x.$1 != y.$1 ? x.$1 - y.$1 : x.$2 - y.$2);
    final descansos = {45, 60, 75, 90, 120, 150, 180, it.descansoSeg}.toList()..sort();
    return Cartao(
      gap: 8,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: c.accentSoft,
              child: Text(
                '${i + 1}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: c.accentDeep),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.nome, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  Pequeno(equipamento(v), muted: true),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Remover',
              icon: Icon(Icons.close_rounded, color: c.muted),
              onPressed: () => _alterar(() => t.itens.removeAt(i)),
            ),
            ReorderableDragStartListener(
              index: i,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(Icons.drag_handle_rounded, color: c.muted),
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(child: _escolha<int>('Séries', it.series, [for (var n = 1; n <= 6; n++) n], (n) => '$n', (n) => _alterar(() => it.series = n))),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: _escolha<(int, int)>(
                v.tempo ? 'Segundos' : 'Repetições',
                (it.repMin, it.repMax),
                reps,
                (r) => r.$1 == r.$2 ? '${r.$1}$un' : '${r.$1}–${r.$2}$un',
                (r) => _alterar(() {
                  it.repMin = r.$1;
                  it.repMax = r.$2;
                }),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 2, child: _escolha<int>('Descanso', it.descansoSeg, descansos, descansoTxt, (d) => _alterar(() => it.descansoSeg = d))),
            const SizedBox(width: 8),
          ],
        ),
      ],
    );
  }

  Widget _escolha<T>(String rotulo, T valor, List<T> opcoes, String Function(T) txt, void Function(T) mudar) => DropdownButtonFormField<T>(
    initialValue: valor,
    isExpanded: true,
    decoration: InputDecoration(labelText: rotulo, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10)),
    items: [
      for (final o in opcoes)
        DropdownMenuItem(
          value: o,
          child: Text(txt(o), overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (x) {
      if (x != null) mudar(x);
    },
  );
}

/// Configurar a semana: qual treino em cada dia, cardio e descanso.
class TelaMinhaSemana extends StatefulWidget {
  final Diario s;
  const TelaMinhaSemana({super.key, required this.s});
  @override
  State<TelaMinhaSemana> createState() => _TelaMinhaSemanaState();
}

class _TelaMinhaSemanaState extends State<TelaMinhaSemana> {
  late final Map<int, String> semana = {for (var d = 0; d < 7; d++) d: _valido(semanaPadrao[d] ?? 'descanso')};

  /// Um treino apagado volta como descanso.
  String _valido(String t) => isPersonalizado(t) && personalizadoDe(t) == null ? 'descanso' : t;

  List<String> get _opcoes => ['A', 'B', 'C', for (final t in widget.s.treinos.values) t.tipo, 'cardio', 'descanso'];

  @override
  Widget build(BuildContext context) {
    final c = context.cores, s = widget.s, p = s.perfil;
    final lim = limiteMusculacao(p), musc = semana.values.where(isMusc).length;
    final avisos = avisosSemana(semana, p), valida = semanaValida(semana, p);
    final temCustom = s.treinos.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Minha semana', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: espacar([
          Pequeno(
            'Escolha o que fazer em cada dia. O Início, a aba Treino, os lembretes e o resumo semanal seguem esta semana.${s.semana == null ? ' Hoje você está usando a semana do plano.' : ''}',
            muted: true,
          ),
          Cartao(
            gap: 4,
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
            children: [
              for (final d in [1, 2, 3, 4, 5, 6, 0])
                Row(
                  children: [
                    SizedBox(
                      width: 78,
                      child: Text(dias[d][0].toUpperCase() + dias[d].substring(1), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    Expanded(
                      child: DropdownButton<String>(
                        value: semana[d],
                        isExpanded: true,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final t in _opcoes)
                            DropdownMenuItem(
                              value: t,
                              child: Row(
                                children: [
                                  Icon(
                                    isMusc(t) ? Icons.fitness_center_rounded : (t == 'cardio' ? Icons.favorite_rounded : Icons.spa_rounded),
                                    size: 18,
                                    color: isMusc(t) ? c.accentDeep : c.muted,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(nomeTipo(t), overflow: TextOverflow.ellipsis)),
                                ],
                              ),
                            ),
                        ],
                        onChanged: (t) {
                          if (t != null) setState(() => semana[d] = t);
                        },
                      ),
                    ),
                  ],
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Pill('$musc ${musc == 1 ? 'dia' : 'dias'} de musculação${lim != null ? ' (máx. $lim)' : ''}', tom: valida ? TomPill.ok : TomPill.warn),
              Pill('${semana.values.where((t) => t == 'cardio').length} de cardio'),
              Pill('${semana.values.where((t) => t == 'descanso').length} de descanso'),
            ],
          ),
          for (final a in avisos) Nota(a, aviso: true),
          if (lim != null)
            Pequeno(
              p == null ? 'Sem a avaliação, o app considera você iniciante. Faça a avaliação no Perfil se já treina há 6 meses ou mais.' : 'Começando (menos de 6 meses de treino), 3 dias de musculação com cardio nos outros é o que dá resultado com segurança. Os dias a mais podem ser cardio.',
              muted: true,
            ),
          if (!temCustom) Pequeno('Quer outro treino além do A, B e C? Use o "Monte seu treino" na aba Treino e ele aparece aqui.', muted: true),
          FilledButton(
            onPressed: valida
                ? () {
                    s.setSemana(semana);
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Semana salva. Os lembretes foram atualizados.')));
                  }
                : null,
            child: const Text('Salvar semana'),
          ),
          if (s.semana != null)
            OutlinedButton(
              onPressed: () {
                s.setSemana(null);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Voltou para a semana do plano.')));
              },
              child: Text(rx != null ? 'Voltar para a semana da avaliação' : 'Voltar para a semana do plano'),
            ),
        ], 14),
      ),
    );
  }
}
