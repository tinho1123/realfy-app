import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../data/alimentos.dart';
import '../logic/nutricao.dart';
import '../screens/coach.dart' show coachUrl;
import '../l10n/tr.dart';

/// Modo com IA: manda a foto do prato para o servidor do coach, que pede ao
/// Claude Haiku para reconhecer os alimentos e estimar as gramas.
/// A pessoa revisa tudo antes de salvar. Sem servidor configurado, o modo fica desligado.
class CoachFoto {
  /// O modo com IA só funciona com o servidor configurado nesta versão e com direito (Premium ou código de acesso).
  /// [credencial] vem de `Diario.credencial('foto')`.
  static bool disponivel(String? credencial) => coachUrl.isNotEmpty && credencial != null && credencial.isNotEmpty;

  static Uri get _url {
    final u = Uri.parse(coachUrl);
    return u.replace(path: '${u.path.replaceAll(RegExp(r'/+$'), '')}/foto');
  }

  static Future<List<ItemRefeicao>> analisar(File foto, String credencial, {http.Client? cliente}) async {
    final bytes = await foto.readAsBytes();
    if (bytes.length > 3 * 1024 * 1024) throw tr('A foto ficou grande demais. Tire de novo um pouco mais longe.');
    final r = await (cliente ?? http.Client())
        .post(
          _url,
          headers: {'content-type': 'application/json', 'authorization': credencial},
          body: jsonEncode({'idioma': idiomaServidor, 'tipo': 'image/jpeg', 'imagem': base64Encode(bytes)}),
        )
        .timeout(const Duration(seconds: 60));
    Map<String, dynamic> j;
    try {
      j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      j = {};
    }
    if (r.statusCode == 401) throw tr('Código de acesso do coach errado. Confira na aba Coach.');
    if (r.statusCode == 403 || r.statusCode == 503) throw '${j['erro'] ?? tr('A foto com IA faz parte do Realfy Premium.')}';
    if (r.statusCode == 429) throw '${j['erro'] ?? tr('Muitas fotos agora. Tente daqui a pouco ou marque os alimentos sem IA.')}';
    if (r.statusCode != 200) throw '${j['erro'] ?? tr('A IA não conseguiu analisar a foto. Tente de novo ou use o modo sem IA.')}';
    return itensDaResposta(j);
  }

  /// Converte a resposta do servidor em itens. Se a IA apontou um alimento da TACO,
  /// os números vêm da tabela; senão ficam como estimativa da IA.
  static List<ItemRefeicao> itensDaResposta(Map j) {
    final out = <ItemRefeicao>[];
    for (final x in (j['itens'] as List? ?? [])) {
      if (x is! Map) continue;
      final gramas = (x['gramas'] as num?)?.toDouble() ?? 0;
      if (gramas <= 0) continue;
      final nome = '${x['nome'] ?? tr('Alimento')}'.trim();
      final tacoId = (x['taco_id'] as num?)?.toInt() ?? 0;
      final taco = tacoId > 0 ? Alimentos.porId('taco:$tacoId') : null;
      if (taco != null) {
        // Prefere o apelido da lista rápida (ex.: "Arroz branco cozido") para contar nos mais usados.
        final rapido = Alimentos.rapidos(const {}).where((a) => a.base == taco.nome).firstOrNull;
        final a = rapido ?? taco;
        out.add(ItemRefeicao(alimentoId: a.id, nome: rapido?.nome ?? nome, fonte: 'TACO', por100: a.por100, gramas: gramas));
      } else {
        double n(String k) => (x[k] as num?)?.toDouble() ?? 0;
        final p100 = Macros(n('kcal100'), n('prot100'), n('carb100'), n('gord100'));
        // Sem valores (id fora da tabela e sem estimativa): aparece para a pessoa trocar, sem somar zero calado.
        final semValores = p100.kcal <= 0 && p100.prot <= 0;
        out.add(
          ItemRefeicao(
            alimentoId: 'ia:${semAcento(nome).replaceAll(RegExp(r'[^a-z0-9]+'), '-')}',
            nome: semValores ? tr('{0} (sem valores: troque pela lista)', [nome]) : nome,
            fonte: tr('IA (estimativa)'),
            por100: p100,
            gramas: gramas,
          ),
        );
      }
    }
    return out;
  }
}
