/// Respostas da avaliação inicial (triagem). Ficam salvas no celular.
class Perfil {
  /// massa, emagrecer, saude
  String objetivo;

  /// m, f
  String sexo;
  int idade;
  double pesoKg;
  int alturaCm;

  /// nunca, iniciante (menos de 6 meses), intermediario (6 meses ou mais)
  String experiencia;

  /// Dias por semana que a pessoa pode treinar (2 a 6).
  int dias;

  /// Onde treina: academia ou casa (sem equipamento).
  String local;

  /// sentado, em_pe, ativo (como é o dia a dia fora do treino)
  String atividade;

  /// Índices das perguntas de saúde respondidas com "sim".
  List<int> saudeSim;

  /// Data da avaliação (início do ciclo).
  String inicio;

  Perfil({
    required this.objetivo,
    required this.sexo,
    required this.idade,
    required this.pesoKg,
    required this.alturaCm,
    required this.experiencia,
    required this.dias,
    this.local = 'academia',
    required this.atividade,
    required this.saudeSim,
    required this.inicio,
  });

  bool get precisaLiberacao => saudeSim.isNotEmpty;
  bool get emCasa => local == 'casa';

  Map<String, dynamic> toJson() => {
    'objetivo': objetivo,
    'sexo': sexo,
    'idade': idade,
    'pesoKg': pesoKg,
    'alturaCm': alturaCm,
    'experiencia': experiencia,
    'dias': dias,
    'local': local,
    'atividade': atividade,
    'saudeSim': saudeSim,
    'inicio': inicio,
  };

  factory Perfil.fromJson(Map<String, dynamic> j) => Perfil(
    objetivo: j['objetivo'] ?? 'massa',
    sexo: j['sexo'] ?? 'm',
    idade: (j['idade'] as num?)?.toInt() ?? 30,
    pesoKg: (j['pesoKg'] as num?)?.toDouble() ?? 70,
    alturaCm: (j['alturaCm'] as num?)?.toInt() ?? 170,
    experiencia: j['experiencia'] ?? 'nunca',
    dias: (j['dias'] as num?)?.toInt() ?? 3,
    local: j['local'] == 'casa' ? 'casa' : 'academia',
    atividade: j['atividade'] ?? 'sentado',
    saudeSim: ((j['saudeSim'] as List?) ?? []).map((e) => (e as num).toInt()).toList(),
    inicio: j['inicio'] ?? '2026-11-16',
  );
}
