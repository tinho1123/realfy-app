import '../data/plano.dart';
import '../models/perfil.dart';
import '../models/treino_personalizado.dart';
import '../l10n/tr.dart';

/// Treinos montados pela pessoa e a semana que ela configurou.
/// Definidos pelo estado do app (Diario) ao carregar e a cada alteração.
Map<String, TreinoPersonalizado> treinosPersonalizados = {};
Map<int, String>? semanaPersonalizada;

/// Treinos em casa do plano (sem equipamento), equivalentes ao A, B e C da academia.
const tiposCasa = ['CA', 'CB', 'CC'];

/// Treinos de musculação: A, B, C do plano, os de casa (CA, CB, CC) e os montados pela pessoa (`p:<id>`).
bool isMusc(String t) => t == 'A' || t == 'B' || t == 'C' || tiposCasa.contains(t) || t.startsWith('p:');
bool isPersonalizado(String t) => t.startsWith('p:');

TreinoPersonalizado? personalizadoDe(String t) => isPersonalizado(t) ? treinosPersonalizados[t.substring(2)] : null;

/// Treino feito em casa: os do plano (CA, CB, CC) ou um montado pela pessoa marcado como "em casa".
bool isCasa(String t) => tiposCasa.contains(t) || personalizadoDe(t)?.local == 'casa';

/// Treino em casa que substitui o da academia num dia em que não dá para ir:
/// A → casa A (superior), B → casa B (pernas), o resto → casa C (corpo inteiro).
String equivalenteCasa(String t) => switch (t) {
  'A' => 'CA',
  'B' => 'CB',
  _ when tiposCasa.contains(t) => t,
  _ => 'CC',
};

/// Localiza uma variante do catálogo e o exercício do plano a que ela pertence.
(Exercicio, Variante)? acharVariante(String id) {
  for (final t in Plano.atual.treinos.values) {
    for (final e in t.ex) {
      for (final v in e.v) {
        if (v.id == id) return (e, v);
      }
    }
  }
  return null;
}

String descansoTxt(int seg) => seg >= 60 && seg % 60 == 0 ? '${seg ~/ 60} min' : (seg > 60 ? tr('{0} min {1} s', [seg ~/ 60, seg % 60]) : '$seg s');

/// Monta o Treino (o mesmo formato do plano) a partir do treino da pessoa,
/// para usar a mesma tela de treino passo a passo, histórico e recordes.
Treino montarTreino(TreinoPersonalizado tp) {
  final ex = <Exercicio>[];
  for (final it in tp.itens) {
    final a = acharVariante(it.variante);
    if (a == null) continue; // exercício removido do catálogo
    final (base, v) = a;
    ex.add(
      Exercicio.personalizado(
        k: v.id,
        base: base,
        // a escolhida primeiro; as outras formas do mesmo exercício ficam para "Fazer de outro jeito"
        v: [v, ...base.v.where((x) => x.id != v.id)],
        series: it.series,
        r: [it.repMin, it.repMax],
        d: descansoTxt(it.descansoSeg),
      ),
    );
  }
  return Treino(tp.nome, tr('{0} {1} · montado por você', [ex.length, ex.length == 1 ? tr('exercício') : tr('exercícios')]), ex);
}

/// Treino de musculação de um tipo (A/B/C ou montado pela pessoa). Nulo se não for musculação
/// ou se o treino montado foi apagado.
Treino? treinoDe(String tipo) {
  final tp = personalizadoDe(tipo);
  if (tp != null) return montarTreino(tp);
  return Plano.atual.treinos[tipo];
}

String nomeTipo(String t) {
  if (isPersonalizado(t)) return personalizadoDe(t)?.nome ?? tr('Treino apagado');
  return Plano.atual.tipoNome[t] ?? t;
}

/// Letra curta para círculos e calendários.
String siglaTipo(String t) {
  if (isPersonalizado(t)) {
    final n = (personalizadoDe(t)?.nome ?? '').trim();
    return n.isEmpty ? '★' : n[0].toUpperCase();
  }
  return switch (t) {
    'CA' || 'CB' || 'CC' => t.substring(1),
    'cardio' => '♥',
    'descanso' => '–',
    _ => t,
  };
}

/// Limite de dias de musculação na semana. Iniciante (menos de 6 meses ou sem avaliação)
/// fica em 3, como na triagem; intermediário escolhe livre.
int? limiteMusculacao(Perfil? p) => p?.experiencia == 'intermediario' ? null : 3;

/// Avisos sobre a semana configurada (não bloqueiam, exceto o limite acima).
List<String> avisosSemana(Map<int, String> semana, Perfil? p) {
  final out = <String>[];
  final musc = semana.values.where(isMusc).length;
  final lim = limiteMusculacao(p);
  if (lim != null && musc > lim) out.add(tr('Para quem está começando, o máximo é {0} dias de musculação por semana.', [lim]));
  if (lim == null && musc > 4) out.add(tr('Mais de 4 dias de musculação pede sono e alimentação em dia para recuperar.'));
  if (!semana.values.any((t) => t == 'descanso')) out.add(tr('Deixe pelo menos 1 dia de descanso: o músculo cresce na recuperação.'));
  for (var d = 0; d < 7; d++) {
    final t = semana[d] ?? 'descanso', amanha = semana[(d + 1) % 7] ?? 'descanso';
    if (isMusc(t) && t == amanha) {
      out.add(tr('O mesmo treino em dois dias seguidos não dá tempo de os músculos recuperarem.'));
      break;
    }
  }
  return out;
}

/// A semana pode ser salva? (respeita o limite de dias de musculação)
bool semanaValida(Map<int, String> semana, Perfil? p) {
  final lim = limiteMusculacao(p);
  return lim == null || semana.values.where(isMusc).length <= lim;
}
