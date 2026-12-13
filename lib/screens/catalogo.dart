import 'package:material_ui/material_ui.dart';

import '../data/plano.dart';
import '../logic/regras.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/musculos.dart';
import '../widgets/tema.dart';
import '../widgets/video_exercicio.dart';
import 'sessao_treino.dart' show passosDe;
import '../l10n/tr.dart';

/// Grupos musculares do catálogo e os músculos de cada um (chaves de widgets/musculos.dart).
const gruposMusculares = <String, List<String>>{
  'Peito': ['peito'],
  'Costas': ['dorsal', 'romboides', 'trapezio', 'lombar'],
  'Ombros': ['ombro_frente', 'ombro_lado', 'ombro_tras'],
  'Bíceps': ['biceps'],
  'Tríceps': ['triceps'],
  'Antebraço': ['antebraco'],
  'Quadríceps': ['quadriceps'],
  'Posterior da coxa': ['posteriores'],
  'Glúteos': ['gluteos'],
  'Adutores': ['adutores'],
  'Panturrilha': ['panturrilha'],
  'Abdômen': ['abdomen', 'obliquos'],
};

/// Um exercício do catálogo: a variante e o exercício do plano a que ela pertence.
class ItemCatalogo {
  final String treino;
  final Exercicio ex;
  final Variante v;
  const ItemCatalogo(this.treino, this.ex, this.v);
  Musculos get musculos => v.musculos ?? ex.musculos ?? const Musculos([], []);
  List<String> get poses => v.poses ?? ex.poses;

  /// Grupos em que o exercício é principal e em que ele só ajuda.
  /// Exercício para fazer em casa, sem equipamento.
  bool get casa => ex.casa || tiposCasa.contains(treino);

  List<String> grupos({bool secundarios = false}) {
    final ms = secundarios ? musculos.s : musculos.p;
    return [
      for (final g in gruposMusculares.entries)
        if (g.value.any(ms.contains)) g.key,
    ];
  }
}

/// Todos os exercícios (academia A, B, C e casa), cada variante uma vez só
/// (um exercício reaproveitado em outro treino aparece no primeiro).
List<ItemCatalogo> itensCatalogo() {
  final vistos = <String>{};
  return [
    for (final t in ['A', 'B', 'C', ...tiposCasa])
      for (final e in plano.treinos[t]!.ex)
        for (final v in e.v)
          if (vistos.add(v.id)) ItemCatalogo(t, e, v),
  ];
}

/// Catálogo de todos os exercícios do app, com busca e filtro por grupo muscular.
/// Com [escolher] = true vira seletor: tocar no exercício devolve o id da variante
/// (usado no "Monte seu treino"); [jaEscolhidos] aparecem marcados e não podem repetir.
class TelaCatalogo extends StatefulWidget {
  final Diario s;
  final String k;
  final bool escolher;
  final Set<String> jaEscolhidos;

  /// Filtro inicial de onde treinar: null (todos), 'academia' ou 'casa'.
  final String? local;
  const TelaCatalogo({super.key, required this.s, required this.k, this.escolher = false, this.jaEscolhidos = const {}, this.local});
  @override
  State<TelaCatalogo> createState() => _TelaCatalogoState();
}

class _TelaCatalogoState extends State<TelaCatalogo> {
  String? _grupo;
  String _busca = '';
  late String _local = widget.local ?? 'todos';

  static String _sem(String t) {
    const de = 'áàâãéêíóôõúç', para = 'aaaaeeiooouc';
    var r = t.toLowerCase();
    for (var i = 0; i < de.length; i++) {
      r = r.replaceAll(de[i], para[i]);
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, todos = itensCatalogo(), q = _sem(_busca.trim());
    final lista = todos.where((x) {
      if (_local == 'casa' && !x.casa) return false;
      if (_local == 'academia' && x.casa) return false;
      if (_grupo != null && !x.grupos().contains(_grupo)) return false;
      if (q.isEmpty) return true;
      final nomesM = [...x.musculos.p, ...x.musculos.s].map((m) => nomesMusculos[m] ?? m).join(' ');
      return _sem('${x.v.nome} ${equipamento(x.v)} $nomesM').contains(q);
    }).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.escolher ? tr('Adicionar exercício') : tr('Catálogo de exercícios'), style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          TextField(
            decoration: InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: tr('Buscar exercício, músculo ou equipamento')),
            onChanged: (t) => setState(() => _busca = t),
          ),
          const SizedBox(height: 12),
          Segmentos(
            opcoes: [('todos', tr('Todos')), ('academia', tr('Academia')), ('casa', tr('Em casa'))],
            valor: _local,
            onChanged: (v) => setState(() => _local = v),
          ),
          if (_local == 'casa') ...[
            const SizedBox(height: 8),
            Pequeno(tr('Sem equipamento: peso do corpo, mochila com livros e garrafas de água.'), muted: true),
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final g in [null, ...gruposMusculares.keys])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(g ?? tr('Todos ({0})', [todos.length])),
                      selected: _grupo == g,
                      onSelected: (_) => setState(() => _grupo = g),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Pequeno(
            lista.isEmpty
                ? tr('Nenhum exercício encontrado.')
                : '${lista.length} ${lista.length == 1 ? tr('exercício') : tr('exercícios')}${_local == 'casa' ? tr(' em casa') : (_local == 'academia' ? tr(' na academia') : '')}${_grupo != null ? tr(' que trabalham {0} como músculo principal', [_grupo]) : ''}',
            muted: true,
          ),
          const SizedBox(height: 8),
          for (final x in lista)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Cartao(
                gap: 6,
                onTap: widget.escolher
                    ? (widget.jaEscolhidos.contains(x.v.id) ? null : () => Navigator.pop(context, x.v.id))
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TelaExercicioCatalogo(s: widget.s, k: widget.k, item: x),
                        ),
                      ),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(x.v.nome, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5)),
                      ),
                      if (!widget.escolher)
                        Icon(Icons.chevron_right, color: c.muted)
                      else if (widget.jaEscolhidos.contains(x.v.id))
                        Pill(tr('já está no treino'), tom: TomPill.ok)
                      else ...[
                        IconButton(
                          tooltip: tr('Ver como fazer'),
                          icon: Icon(Icons.info_outline_rounded, color: c.muted),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TelaExercicioCatalogo(s: widget.s, k: widget.k, item: x),
                            ),
                          ),
                        ),
                        Icon(Icons.add_circle_rounded, color: c.accent),
                      ],
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final g in x.grupos()) Pill(g, tom: TomPill.ok),
                      for (final g in x.grupos(secundarios: true).where((g) => !x.grupos().contains(g))) Pill(g),
                    ],
                  ),
                  Pequeno('${equipamento(x.v)} · ${nomeTipo(x.treino)}', muted: true),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Ficha de um exercício do catálogo: movimento, músculos, como fazer, vídeo e alternativas.
class TelaExercicioCatalogo extends StatelessWidget {
  final Diario s;
  final String k;
  final ItemCatalogo item;
  const TelaExercicioCatalogo({super.key, required this.s, required this.k, required this.item});

  @override
  Widget build(BuildContext context) {
    final c = context.cores, x = item, uv = ultimaVez(s.dias, x.v.id, addDays(k, 1));
    final outras = x.ex.v.where((o) => o.id != x.v.id).toList();
    return Scaffold(
      appBar: AppBar(title: Text(x.v.nome, overflow: TextOverflow.ellipsis)),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: espacar([
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Pill(equipamento(x.v)),
                Pill('${nomeTipo(x.treino)} · ${plano.treinos[x.treino]!.sub}'),
                if (uv != null) Pill(tr('última vez {0}', [fmtData(uv.k)]), tom: TomPill.ok),
              ],
            ),
            ParPoses(x.poses[0], tr('Início'), x.poses[1], x.poses[1] == 'plankBad' ? tr('Errado: quadril caído') : tr('Fim')),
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
                MapaMusculos(principais: x.musculos.p, secundarios: x.musculos.s),
              ],
            ),
            Cartao(
              gap: 10,
              children: [
                Row(
                  children: [
                    Icon(Icons.menu_book_rounded, size: 20, color: c.accentDeep),
                    const SizedBox(width: 8),
                    Titulo(tr('Como fazer'), size: 16),
                  ],
                ),
                for (final (i, p) in passosDe(x.v.tec ?? x.ex.tec).indexed) Text('${i + 1}. $p', style: const TextStyle(fontSize: 14.5, height: 1.4)),
                if (uv != null) Pequeno(tr('Sua última vez: {0}', [fmtSets(uv.sets, tempo: x.v.tempo)]), muted: true),
              ],
            ),
            CartaoVideo(s: s, varianteId: x.v.id, nome: x.v.nome, padrao: x.v.yt),
            if (outras.isNotEmpty)
              Cartao(
                gap: 8,
                children: [
                  Titulo(tr('Outras formas de fazer'), size: 16),
                  for (final o in outras)
                    InkWell(
                      onTap: () => Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TelaExercicioCatalogo(s: s, k: k, item: ItemCatalogo(x.treino, x.ex, o)),
                        ),
                      ),
                      child: LinhaEntre(
                        Text(o.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Pequeno(equipamento(o), muted: true),
                            Icon(Icons.chevron_right, color: c.muted),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
          ], 16),
        ),
      ),
    );
  }
}
