import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../util/datas.dart';
import 'tema.dart';

/// Bonecos dos exercícios (assets/poses.json), desenhados num quadro de 200×140.
class Poses {
  static Map<String, dynamic> _p = {};
  static Future<void> carregar() async => _p = jsonDecode(await rootBundle.loadString('assets/poses.json'));
  static Map<String, dynamic>? get(String n) => _p[n];
}

class Pose extends StatelessWidget {
  final String nome, legenda;
  const Pose(this.nome, this.legenda, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 200 / 140,
            child: CustomPaint(
              painter: _PosePainter(Poses.get(nome), c),
              child: Semantics(label: legenda),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(2),
            child: Text(
              legenda.toUpperCase(),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .6, color: c.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Só o desenho, sem moldura.
class PoseSimples extends StatelessWidget {
  final String nome;
  const PoseSimples(this.nome, {super.key});
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 200 / 140,
    child: CustomPaint(painter: _PosePainter(Poses.get(nome), context.cores)),
  );
}

class ParPoses extends StatelessWidget {
  final String a, b, la, lb;
  const ParPoses(this.a, this.la, this.b, this.lb, {super.key});
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: Pose(a, la)),
      const SizedBox(width: 8),
      Expanded(child: Pose(b, lb)),
    ],
  );
}

class _PosePainter extends CustomPainter {
  final Map<String, dynamic>? p;
  final Cores c;
  _PosePainter(this.p, this.c);

  Color _cor(String? n) => switch (n) {
    'line' => c.line,
    'eq' => c.muted,
    'muted' => c.muted,
    'accent' => c.accent,
    'ok' => c.ok,
    'warn' => c.warn,
    _ => c.fig,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (p == null) return;
    canvas.scale(size.width / 200, size.height / 140);
    for (final op in (p!['ops'] as List)) {
      final pts = (op['p'] as List?)?.map((e) => (e as num).toDouble()).toList();
      final o = ((op['o'] ?? 1) as num).toDouble();
      switch (op['t']) {
        case 'rect':
          canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(pts![0], pts[1], pts[2], pts[3]), const Radius.circular(2)),
            Paint()..color = _cor(op['c']).withValues(alpha: o),
          );
        case 'circle':
          final paint = Paint()..color = _cor(op['c']).withValues(alpha: o);
          if (op['fill'] == false) {
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = (op['w'] as num).toDouble();
          }
          canvas.drawCircle(Offset(pts![0], pts[1]), pts[2], paint);
        case 'line':
          final paint = Paint()
            ..color = _cor(op['c']).withValues(alpha: o)
            ..strokeWidth = (op['w'] as num).toDouble()
            ..strokeCap = op['round'] == true ? StrokeCap.round : StrokeCap.butt;
          final a = Offset(pts![0], pts[1]), b = Offset(pts[2], pts[3]);
          op['dash'] == true
              ? _tracejado(
                  canvas,
                  Path()
                    ..moveTo(a.dx, a.dy)
                    ..lineTo(b.dx, b.dy),
                  paint,
                  4,
                  4,
                )
              : canvas.drawLine(a, b, paint);
        case 'arrow':
          _seta(canvas, op['d'] as List);
      }
    }
    void poli(List l, bool claro) {
      final path = Path();
      for (var i = 0; i < l.length; i += 2) {
        final x = (l[i] as num).toDouble(), y = (l[i + 1] as num).toDouble();
        i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = c.fig.withValues(alpha: claro ? .35 : 1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    for (final l in p!['f'] as List) {
      poli(l, true);
    }
    for (final l in p!['n'] as List) {
      poli(l, false);
    }
    final h = p!['h'] as List;
    canvas.drawCircle(Offset((h[0] as num).toDouble(), (h[1] as num).toDouble()), 9, Paint()..color = c.fig);
  }

  void _seta(Canvas canvas, List segs) {
    final path = Path();
    var last = Offset.zero, prev = Offset.zero;
    for (final s in segs) {
      final v = (s as List).sublist(1).map((e) => (e as num).toDouble()).toList();
      switch (s[0]) {
        case 'M':
          path.moveTo(v[0], v[1]);
          last = Offset(v[0], v[1]);
        case 'L':
          path.lineTo(v[0], v[1]);
          prev = last;
          last = Offset(v[0], v[1]);
        case 'Q':
          path.quadraticBezierTo(v[0], v[1], v[2], v[3]);
          prev = Offset(v[0], v[1]);
          last = Offset(v[2], v[3]);
      }
    }
    final paint = Paint()
      ..color = c.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    _tracejado(canvas, path, paint, 4, 3);
    final ang = math.atan2(last.dy - prev.dy, last.dx - prev.dx);
    final tip = last + Offset(math.cos(ang), math.sin(ang)) * 2;
    Offset pt(double a, double r) => tip + Offset(math.cos(a), math.sin(a)) * r;
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(pt(ang + 2.6, 6).dx, pt(ang + 2.6, 6).dy)
        ..lineTo(pt(ang - 2.6, 6).dx, pt(ang - 2.6, 6).dy)
        ..close(),
      Paint()..color = c.accent,
    );
  }

  void _tracejado(Canvas canvas, Path path, Paint paint, double on, double off) {
    paint.style = PaintingStyle.stroke;
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + on, m.length)), paint);
        d += on + off;
      }
    }
  }

  @override
  bool shouldRepaint(_PosePainter old) => old.p != p || old.c != c;
}

/// Barras dos últimos 7 dias com linha de meta.
class Barras7 extends StatelessWidget {
  final String k;
  final double? Function(String dk) valor;
  final double meta;
  final bool horas;
  const Barras7({super.key, required this.k, required this.valor, required this.meta, this.horas = false});
  @override
  Widget build(BuildContext context) {
    final ks = [for (var i = 6; i >= 0; i--) addDays(k, -i)];
    return AspectRatio(
      aspectRatio: 320 / 130,
      child: CustomPaint(painter: _BarrasPainter(ks, ks.map(valor).toList(), meta, horas, context.cores)),
    );
  }
}

class _BarrasPainter extends CustomPainter {
  final List<String> ks;
  final List<double?> vals;
  final double meta;
  final bool horas;
  final Cores c;
  _BarrasPainter(this.ks, this.vals, this.meta, this.horas, this.c);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 320, size.height / 130);
    const W = 320.0, H = 130.0, top = 10.0, bot = 22.0, bw = W / 7;
    final mx = math.max(meta * 1.25, vals.fold<double>(0, (a, v) => math.max(a, v ?? 0)));
    double y(double v) => top + (H - top - bot) * (1 - v / mx);
    final dash = Paint()
      ..color = c.ok
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < W; x += 8) {
      canvas.drawLine(Offset(x, y(meta)), Offset(x + 4, y(meta)), dash);
    }
    _txt(canvas, 'meta ${meta.round()}${horas ? 'h' : ' g'}', Offset(W - 2, y(meta) - 14), c.muted, alinhar: 1);
    for (var i = 0; i < 7; i++) {
      final v = vals[i], x = i * bw + bw * .2, w = bw * .6;
      if (v != null && v > 0) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y(v), w, H - bot - y(v)), const Radius.circular(3)), Paint()..color = c.accent);
        _txt(canvas, horas ? fmtH(v) : '${v.round()}', Offset(x + w / 2, y(v) - 14), c.muted, alinhar: .5);
      }
      _txt(canvas, dias[diaSemana(ks[i])].substring(0, 3), Offset(x + w / 2, H - 16), c.muted, alinhar: .5);
    }
    canvas.drawLine(const Offset(0, H - bot), const Offset(W, H - bot), Paint()..color = c.line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Linha ao longo do tempo (peso ou carga). `vazio` = ponto sem preenchimento.
class GraficoLinha extends StatelessWidget {
  final List<(String, double, bool)> pts;
  final bool porIndice;
  const GraficoLinha(this.pts, {super.key, this.porIndice = false});
  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 320 / 130,
    child: CustomPaint(painter: _LinhaPainter(pts, porIndice, context.cores)),
  );
}

class _LinhaPainter extends CustomPainter {
  final List<(String, double, bool)> pts;
  final bool porIndice;
  final Cores c;
  _LinhaPainter(this.pts, this.porIndice, this.c);
  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    canvas.scale(size.width / 320, size.height / 130);
    const W = 320.0, H = 130.0, L = 34.0, R = 10.0, T = 12.0, B = 22.0;
    var mn = pts.map((p) => p.$2).reduce(math.min) - .5, mx = pts.map((p) => p.$2).reduce(math.max) + .5;
    if (mx - mn < 2) {
      mn -= 1;
      mx += 1;
    }
    final t0 = parseKey(pts.first.$1).millisecondsSinceEpoch.toDouble();
    var t1 = parseKey(pts.last.$1).millisecondsSinceEpoch.toDouble();
    if (t1 == t0) t1 = t0 + 864e5;
    double X(int i) => L + (W - L - R) * (porIndice ? i / (pts.length - 1) : (parseKey(pts[i].$1).millisecondsSinceEpoch - t0) / (t1 - t0));
    double Y(double v) => T + (H - T - B) * (1 - (v - mn) / (mx - mn));
    for (final v in [mn + .5, (mn + mx) / 2, mx - .5]) {
      canvas.drawLine(Offset(L, Y(v)), Offset(W - R, Y(v)), Paint()..color = c.line);
      _txt(canvas, fmtKg(double.parse(v.toStringAsFixed(1))), Offset(L - 4, Y(v) - 7), c.muted, alinhar: 1);
    }
    final cheios = [
      for (var i = 0; i < pts.length; i++)
        if (!pts[i].$3) i,
    ];
    if (cheios.length > 1) {
      final path = Path()..moveTo(X(cheios.first), Y(pts[cheios.first].$2));
      for (final i in cheios.skip(1)) {
        path.lineTo(X(i), Y(pts[i].$2));
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = c.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    for (var i = 0; i < pts.length; i++) {
      final o = Offset(X(i), Y(pts[i].$2));
      canvas.drawCircle(o, 4, Paint()..color = pts[i].$3 ? c.surface : c.accent);
      canvas.drawCircle(
        o,
        4,
        Paint()
          ..color = c.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    _txt(canvas, fmtData(pts.first.$1), const Offset(L, H - 16), c.muted);
    _txt(canvas, fmtData(pts.last.$1), const Offset(W - R, H - 16), c.muted, alinhar: 1);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

void _txt(Canvas canvas, String t, Offset o, Color cor, {double alinhar = 0}) {
  final tp = TextPainter(
    text: TextSpan(
      text: t,
      style: TextStyle(color: cor, fontSize: 10),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, Offset(o.dx - tp.width * alinhar, o.dy));
}
