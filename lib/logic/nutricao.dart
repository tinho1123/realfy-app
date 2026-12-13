import '../models/dia.dart';
import '../util/datas.dart';
import '../l10n/tr.dart';

/// Energia e macronutrientes: kcal, proteína, carboidrato e gordura (gramas).
class Macros {
  final double kcal, prot, carb, gord;
  const Macros(this.kcal, this.prot, this.carb, this.gord);
  static const zero = Macros(0, 0, 0, 0);

  Macros operator +(Macros o) => Macros(kcal + o.kcal, prot + o.prot, carb + o.carb, gord + o.gord);
  Macros vezes(double f) => Macros(kcal * f, prot * f, carb * f, gord * f);

  factory Macros.fromJson(Map j) => Macros(_d(j['kcal']), _d(j['p']), _d(j['c']), _d(j['g']));
  Map<String, dynamic> toJson() => {'kcal': _r(kcal), 'p': _r(prot), 'c': _r(carb), 'g': _r(gord)};
}

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
double _r(double v) => (v * 10).round() / 10;

/// Um alimento dentro de uma refeição: guarda os valores por 100 g para a conta
/// continuar certa mesmo se a tabela mudar depois.
class ItemRefeicao {
  final String alimentoId, nome, fonte;
  final Macros por100;
  double gramas;

  /// Medida caseira escolhida (ex.: "concha média") e quantas. Nulo = digitou gramas.
  String? medida;
  double? qtd;

  ItemRefeicao({required this.alimentoId, required this.nome, required this.fonte, required this.por100, required this.gramas, this.medida, this.qtd});

  Macros get total => por100.vezes(gramas / 100);

  String get quantidadeTxt {
    if (medida != null && qtd != null) return '${fmtQtd(qtd!)} $medida · ${gramas.round()} g';
    return '${gramas.round()} g';
  }

  factory ItemRefeicao.fromJson(Map j) => ItemRefeicao(
    alimentoId: '${j['id'] ?? ''}',
    nome: '${j['nome'] ?? ''}',
    fonte: '${j['fonte'] ?? ''}',
    por100: Macros.fromJson((j['por100'] as Map?) ?? const {}),
    gramas: _d(j['gramas']),
    medida: j['medida'] as String?,
    qtd: (j['qtd'] as num?)?.toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'id': alimentoId,
    'nome': nome,
    'fonte': fonte,
    'por100': por100.toJson(),
    'gramas': _r(gramas),
    if (medida != null) 'medida': medida,
    if (qtd != null) 'qtd': qtd,
  };

  ItemRefeicao copia() => ItemRefeicao.fromJson(toJson());
}

String fmtQtd(double q) => q == q.roundToDouble() ? '${q.round()}' : q.toStringAsFixed(1).dec;

Macros somaItens(Iterable<ItemRefeicao> itens) => itens.fold(Macros.zero, (a, i) => a + i.total);

/// Quantas vezes cada alimento apareceu nas refeições dos últimos [dias] dias.
Map<String, int> usosAlimentos(Map<String, Dia> dias, String k, {int janela = 60}) {
  final inicio = addDays(k, -janela);
  final out = <String, int>{};
  dias.forEach((dk, d) {
    if (dk.compareTo(inicio) < 0 || dk.compareTo(k) > 0) return;
    for (final r in d.refeicoes) {
      for (final i in r.itens) {
        out[i.alimentoId] = (out[i.alimentoId] ?? 0) + 1;
      }
    }
  });
  return out;
}

/// Texto da barra de meta: "Faltam 42 g de proteína" ou "Meta de proteína batida".
String faltaProteina(double total, int meta) {
  final f = (meta - total).round();
  return f > 0 ? tr('Faltam {0} g de proteína', [f]) : tr('Meta de proteína batida');
}

String faltaKcal(double total, int meta) {
  final f = (meta - total).round();
  if (f > 0) return tr('Faltam {0} kcal', [f]);
  if (f > -150) return tr('Calorias do dia batidas');
  return tr('{0} kcal acima da meta', [-f]);
}
