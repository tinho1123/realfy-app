import '../models/perfil.dart';
import '../servicos/coach_foto.dart';
import 'nutricao.dart';
import 'prescricao.dart';
import '../l10n/tr.dart';

/// Um alimento do plano gerado: o item com os valores (TACO ou estimativa da IA) e a medida caseira.
class ItemPlano {
  final ItemRefeicao item;
  final String medida;
  const ItemPlano(this.item, this.medida);
}

class RefeicaoPlano {
  final String nome, horario;
  final List<ItemPlano> itens;
  const RefeicaoPlano(this.nome, this.horario, this.itens);
  Macros get total => somaItens(itens.map((i) => i.item));
}

/// Plano alimentar do "Monte sua nutrição", lido do JSON que o servidor devolve (e fica salvo no celular).
/// As contas de calorias e proteína são feitas aqui, pela Tabela TACO, não pela IA.
class PlanoNutricao {
  final String resumo, obs;
  final List<RefeicaoPlano> refeicoes;
  final List<String> trocas, dicas;
  final List<(String, String)> listaCompras;
  const PlanoNutricao({
    required this.resumo,
    required this.obs,
    required this.refeicoes,
    required this.trocas,
    required this.dicas,
    required this.listaCompras,
  });

  Macros get total => refeicoes.fold(Macros.zero, (a, r) => a + r.total);

  static List<String> _textos(Object? v) => [for (final x in (v is List ? v : const [])) '$x'.trim()]..removeWhere((t) => t.isEmpty);

  factory PlanoNutricao.fromJson(Map j) {
    final refeicoes = <RefeicaoPlano>[];
    for (final r in (j['refeicoes'] is List ? j['refeicoes'] as List : const [])) {
      if (r is! Map) continue;
      final itens = <ItemPlano>[];
      for (final x in (r['itens'] is List ? r['itens'] as List : const [])) {
        if (x is! Map) continue;
        final it = CoachFoto.itensDaResposta({
          'itens': [x],
        }).firstOrNull;
        if (it != null) itens.add(ItemPlano(it, '${x['medida'] ?? ''}'.trim()));
      }
      if (itens.isNotEmpty) refeicoes.add(RefeicaoPlano('${r['nome'] ?? tr('Refeição')}', '${r['horario'] ?? ''}', itens));
    }
    return PlanoNutricao(
      resumo: '${j['resumo'] ?? ''}'.trim(),
      obs: '${j['obs'] ?? ''}'.trim(),
      refeicoes: refeicoes,
      trocas: _textos(j['trocas']),
      dicas: _textos(j['dicas']),
      listaCompras: [
        for (final x in (j['lista_compras'] is List ? j['lista_compras'] as List : const []))
          if (x is Map && '${x['item'] ?? ''}'.trim().isNotEmpty) ('${x['item']}'.trim(), '${x['quantidade'] ?? ''}'.trim()),
      ],
    );
  }

  /// Lista de compras em texto, para copiar e colar no app do mercado.
  String get listaComprasTexto => [tr('Lista de compras da semana (Realfy)'), for (final (i, q) in listaCompras) '- $i${q.isEmpty ? '' : ': $q'}'].join('\n');
}

/// Metas mandadas ao servidor: as mesmas da avaliação (calorias e o meio da faixa de proteína).
Map<String, dynamic> metasNutricao(Prescricao r) => {
  'kcal': r.kcal,
  'prot': ((r.protMin + r.protMax) / 2).round(),
  'objetivo': nomesObjetivo[r.objetivo] ?? r.objetivo,
};

/// Resumo da pessoa para a IA (sem nome nem dados que identifiquem).
String perfilNutricao(Perfil p) => [
  p.sexo == 'f' ? 'mulher' : 'homem',
  '${p.idade} anos',
  '${p.pesoKg.toStringAsFixed(p.pesoKg % 1 == 0 ? 0 : 1)} kg',
  '${p.alturaCm} cm',
  tr('treina {0}x por semana', [p.dias]),
  switch (p.atividade) {
    'em_pe' => tr('trabalha em pé'),
    'ativo' => tr('dia a dia ativo'),
    _ => tr('trabalha sentado'),
  },
  if (p.precisaLiberacao) tr('respondeu sim em perguntas de saúde (pedir liberação médica)'),
].join(', ');
