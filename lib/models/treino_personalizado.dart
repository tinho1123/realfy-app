/// Treino montado pela própria pessoa ("Monte seu treino"). Fica salvo no celular.
class ItemTreino {
  /// Id da variante do catálogo (ex.: supino-halter).
  String variante;
  int series, repMin, repMax, descansoSeg;

  ItemTreino({required this.variante, required this.series, required this.repMin, required this.repMax, required this.descansoSeg});

  Map<String, dynamic> toJson() => {
    'v': variante,
    's': series,
    'r': [repMin, repMax],
    'd': descansoSeg,
  };

  factory ItemTreino.fromJson(Map<String, dynamic> j) {
    final r = ((j['r'] as List?) ?? [8, 12]).map((e) => (e as num).toInt()).toList();
    return ItemTreino(
      variante: j['v'],
      series: (j['s'] as num?)?.toInt() ?? 3,
      repMin: r.first,
      repMax: r.length > 1 ? r[1] : r.first,
      descansoSeg: (j['d'] as num?)?.toInt() ?? 90,
    );
  }

  ItemTreino copia() => ItemTreino(variante: variante, series: series, repMin: repMin, repMax: repMax, descansoSeg: descansoSeg);
}

class TreinoPersonalizado {
  /// Id estável (o "tipo" do dia fica `p:<id>`).
  final String id;
  String nome;
  List<ItemTreino> itens;

  TreinoPersonalizado({required this.id, required this.nome, required this.itens});

  String get tipo => 'p:$id';

  Map<String, dynamic> toJson() => {'id': id, 'nome': nome, 'itens': itens.map((i) => i.toJson()).toList()};

  factory TreinoPersonalizado.fromJson(Map<String, dynamic> j) => TreinoPersonalizado(
    id: '${j['id']}',
    nome: j['nome'] ?? 'Meu treino',
    itens: ((j['itens'] as List?) ?? []).map((i) => ItemTreino.fromJson(Map<String, dynamic>.from(i))).toList(),
  );

  TreinoPersonalizado copia() => TreinoPersonalizado(id: id, nome: nome, itens: itens.map((i) => i.copia()).toList());
}
