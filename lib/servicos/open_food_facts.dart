import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/alimentos.dart';
import '../logic/nutricao.dart';
import '../util/versao.dart';
import '../l10n/tr.dart';

/// Busca um produto industrializado pelo código de barras no Open Food Facts
/// (base aberta e gratuita, sem cadastro). Precisa de internet.
class OpenFoodFacts {
  static Future<Alimento?> buscar(String codigo, {http.Client? cliente}) async {
    final c = codigo.replaceAll(RegExp(r'\D'), '');
    if (c.length < 8) return null;
    final uri = Uri.https('world.openfoodfacts.org', '/api/v2/product/$c', {
      'fields': 'product_name,product_name_pt,brands,nutriments,serving_quantity,serving_size',
    });
    final r = await (cliente ?? http.Client())
        // O Open Food Facts pede que cada app se identifique (sem dados pessoais).
        .get(uri, headers: {'User-Agent': tr('Realfy/{0} (app Android)', [appVersao])})
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw tr('O Open Food Facts não respondeu (erro {0}).', [r.statusCode]);
    return deJson(c, jsonDecode(utf8.decode(r.bodyBytes)) as Map);
  }

  /// Converte a resposta da API num alimento (por 100 g). Nulo se não achou ou não tem tabela nutricional.
  static Alimento? deJson(String codigo, Map j) {
    final p = j['product'];
    if (j['status'] != 1 || p is! Map) return null;
    final n = (p['nutriments'] as Map?) ?? const {};
    double? v(String k) {
      final x = n[k];
      return x is num ? x.toDouble() : double.tryParse('$x'.replaceAll(',', '.'));
    }

    var kcal = v('energy-kcal_100g');
    final kj = v('energy_100g');
    if (kcal == null && kj != null) kcal = kj / 4.184;
    final prot = v('proteins_100g'), carb = v('carbohydrates_100g'), gord = v('fat_100g');
    if (kcal == null && prot == null) return null;
    final nome = [
      '${p['product_name_pt'] ?? ''}'.trim().isNotEmpty ? '${p['product_name_pt']}'.trim() : '${p['product_name'] ?? ''}'.trim(),
      '${p['brands'] ?? ''}'.split(',').first.trim(),
    ].where((s) => s.isNotEmpty).join(' · ');
    final porcao = (p['serving_quantity'] is num) ? (p['serving_quantity'] as num).toDouble() : double.tryParse('${p['serving_quantity'] ?? ''}');
    return Alimento(
      id: 'off:$codigo',
      nome: nome.isEmpty ? tr('Produto {0}', [codigo]) : nome,
      fonte: 'Open Food Facts',
      por100: Macros(kcal ?? 0, prot ?? 0, carb ?? 0, gord ?? 0),
      medidas: [if (porcao != null && porcao > 0) Medida(tr('porção do rótulo'), porcao)],
    );
  }
}
