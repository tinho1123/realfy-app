/// Datas no formato AAAA-MM-DD (chave de cada dia) e formatação em português.
const dias = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'];
const meses = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];

String pad(int n) => n.toString().padLeft(2, '0');
String keyOf(DateTime d) => '${d.year}-${pad(d.month)}-${pad(d.day)}';
DateTime parseKey(String k) {
  final a = k.split('-');
  return DateTime(int.parse(a[0]), int.parse(a[1]), int.parse(a[2]));
}

String addDays(String k, int n) {
  final d = parseKey(k);
  return keyOf(DateTime(d.year, d.month, d.day + n));
}

int diffDays(String a, String b) => parseKey(b).difference(parseKey(a)).inHours ~/ 24;
String hoje() => keyOf(DateTime.now());
String agoraHM() {
  final d = DateTime.now();
  return '${pad(d.hour)}:${pad(d.minute)}';
}

/// Dart: weekday 1=segunda..7=domingo. Aqui usamos 0=domingo..6=sábado (igual ao JS).
int diaSemana(String k) => parseKey(k).weekday % 7;
String fmtData(String k) {
  final d = parseKey(k);
  return '${d.day} ${meses[d.month - 1]}';
}

String fmtDiaLongo(String k) {
  final d = parseKey(k);
  return '${dias[diaSemana(k)]}, ${d.day} de ${meses[d.month - 1]}';
}

String fmtKg(num? n) {
  if (n == null) return '?';
  final s = n == n.roundToDouble() ? n.toInt().toString() : n.toString();
  return s.replaceAll('.', ',');
}

double? num_(String? v) {
  if (v == null) return null;
  final s = v.replaceAll(',', '.').trim();
  if (s.isEmpty) return null;
  return double.tryParse(s);
}

int? hm2min(String? s) {
  if (s == null || !RegExp(r'^\d{1,2}:\d{2}$').hasMatch(s)) return null;
  final a = s.split(':');
  return int.parse(a[0]) * 60 + int.parse(a[1]);
}

double? horasSono(String? deitou, String? acordou) {
  final a = hm2min(deitou), b = hm2min(acordou);
  if (a == null || b == null) return null;
  var d = b - a;
  if (d <= 0) d += 1440;
  return d / 60;
}

String fmtH(double? h) {
  if (h == null) return '—';
  final m = (h * 60).round();
  return '${m ~/ 60}h${pad(m % 60)}';
}
