/// Modelos dos registros diários. Tudo vira JSON para salvar (hoje no celular, amanhã num banco).
class Serie {
  double? kg;
  int? reps;
  bool ok;
  Serie({this.kg, this.reps, this.ok = false});
  factory Serie.fromJson(Map<String, dynamic> j) => Serie(kg: (j['kg'] as num?)?.toDouble(), reps: (j['reps'] as num?)?.round(), ok: j['ok'] == true);
  Map<String, dynamic> toJson() => {'kg': kg, 'reps': reps, 'ok': ok};
  bool get temDado => kg != null || reps != null;
}

class Refeicao {
  final String id, hora, desc;
  final int prot;
  Refeicao({required this.id, required this.hora, required this.desc, required this.prot});
  factory Refeicao.fromJson(Map<String, dynamic> j) => Refeicao(
    id: '${j['id'] ?? DateTime.now().microsecondsSinceEpoch}',
    hora: '${j['hora'] ?? ''}',
    desc: '${j['desc'] ?? ''}',
    prot: (j['prot'] as num?)?.round() ?? 0,
  );
  Map<String, dynamic> toJson() => {'id': id, 'hora': hora, 'desc': desc, 'prot': prot};
}

class Checkin {
  int? disp;
  String? dor, obs, analise, salvo;
  Checkin({this.disp, this.dor, this.obs, this.analise, this.salvo});
  factory Checkin.fromJson(Map<String, dynamic> j) =>
      Checkin(disp: (j['disp'] as num?)?.round(), dor: j['dor'], obs: j['obs'], analise: j['analise'], salvo: j['salvo']);
  Map<String, dynamic> toJson() => {'disp': disp, 'dor': dor, 'obs': obs, 'analise': analise, 'salvo': salvo};
}

class Dia {
  final String date;
  String? tipo; // A, B, C, cardio, descanso
  String? status; // comecou, feito, pulou
  String? inicio, fim, obsHist;
  Map<String, List<Serie?>> ex = {};
  Map<String, String> variante = {};
  Map<String, String> notas = {};
  double? cardioMin;
  String? cardioAp;
  bool along = false;
  List<String> alongFeitos = [];

  /// Exercícios pulados (máquina ocupada) e não feitos no fim do treino.
  List<String> pulados = [];
  List<Refeicao> refeicoes = [];
  String? deitou, acordou;
  double? pesoKg;

  /// Água bebida no dia, em ml.
  int aguaMl = 0;
  bool pesoJejum = true;
  Checkin? checkin;
  bool fotos = false;

  /// Fotos de progresso tiradas no dia: pose (frente, lado, costas) → nome do arquivo no celular.
  Map<String, String> fotosArq = {};
  String? atualizado;

  Dia(this.date);

  factory Dia.fromJson(String date, Map<String, dynamic> j) {
    final d = Dia(date)
      ..tipo = j['tipo']
      ..status = j['status']
      ..inicio = j['inicio']
      ..fim = j['fim']
      ..obsHist = j['obsHist']
      ..along = j['along'] == true
      ..fotos = j['fotos'] == true
      ..fotosArq = ((j['fotosArq'] as Map?) ?? {}).map((k, v) => MapEntry('$k', '$v'))
      ..pulados = ((j['pulados'] as List?) ?? []).map((e) => '$e').toList()
      ..alongFeitos = ((j['alongFeitos'] as List?) ?? []).map((e) => '$e').toList()
      ..aguaMl = (j['agua'] as num?)?.round() ?? 0
      ..atualizado = j['atualizado'];
    (j['ex'] as Map?)?.forEach((k, v) {
      d.ex['$k'] = (v as List).map((s) => s == null ? null : Serie.fromJson(Map<String, dynamic>.from(s))).toList();
    });
    (j['var'] as Map?)?.forEach((k, v) => d.variante['$k'] = '$v');
    (j['notas'] as Map?)?.forEach((k, v) => d.notas['$k'] = '$v');
    final c = j['cardio'] as Map?;
    if (c != null) {
      d.cardioMin = (c['min'] as num?)?.toDouble();
      d.cardioAp = c['ap'];
    }
    d.refeicoes = ((j['refeicoes'] as List?) ?? []).map((m) => Refeicao.fromJson(Map<String, dynamic>.from(m))).toList();
    final s = j['sono'] as Map?;
    if (s != null) {
      d.deitou = s['deitou'];
      d.acordou = s['acordou'];
    }
    final p = j['peso'] as Map?;
    if (p != null && p['kg'] != null) {
      d.pesoKg = (p['kg'] as num).toDouble();
      d.pesoJejum = p['jejum'] != false;
    }
    if (j['checkin'] is Map) d.checkin = Checkin.fromJson(Map<String, dynamic>.from(j['checkin']));
    return d;
  }

  Map<String, dynamic> toJson() => {
    'date': date,
    if (pulados.isNotEmpty) 'pulados': pulados,
    if (alongFeitos.isNotEmpty) 'alongFeitos': alongFeitos,
    if (tipo != null) 'tipo': tipo,
    if (status != null) 'status': status,
    if (inicio != null) 'inicio': inicio,
    if (fim != null) 'fim': fim,
    if (obsHist != null) 'obsHist': obsHist,
    if (ex.isNotEmpty) 'ex': ex.map((k, v) => MapEntry(k, v.map((s) => s?.toJson()).toList())),
    if (variante.isNotEmpty) 'var': variante,
    if (notas.isNotEmpty) 'notas': notas,
    if (cardioMin != null || cardioAp != null) 'cardio': {'min': cardioMin, 'ap': cardioAp},
    if (along) 'along': true,
    if (refeicoes.isNotEmpty) 'refeicoes': refeicoes.map((m) => m.toJson()).toList(),
    if (deitou != null || acordou != null) 'sono': {'deitou': deitou, 'acordou': acordou},
    if (pesoKg != null) 'peso': {'kg': pesoKg, 'jejum': pesoJejum},
    if (aguaMl > 0) 'agua': aguaMl,
    if (checkin != null) 'checkin': checkin!.toJson(),
    if (fotos) 'fotos': true,
    if (fotosArq.isNotEmpty) 'fotosArq': fotosArq,
    if (atualizado != null) 'atualizado': atualizado,
  };

  Dia copia() => Dia.fromJson(date, toJson());
  int get proteina => refeicoes.fold(0, (a, m) => a + m.prot);
  double? get sonoHoras => horasSonoDe(deitou, acordou);
}

double? horasSonoDe(String? a, String? b) {
  int? m(String? s) {
    if (s == null || !RegExp(r'^\d{1,2}:\d{2}$').hasMatch(s)) return null;
    final p = s.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  final x = m(a), y = m(b);
  if (x == null || y == null) return null;
  var d = y - x;
  if (d <= 0) d += 1440;
  return d / 60;
}

class ChatMsg {
  final String role; // user, assistant, sys
  final String content;
  ChatMsg(this.role, this.content);
  factory ChatMsg.fromJson(Map<String, dynamic> j) => ChatMsg('${j['role']}', '${j['content']}');
  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}
