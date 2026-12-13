import 'package:material_ui/material_ui.dart';

import 'tema.dart';
import '../l10n/tr.dart';

/// Nomes dos músculos usados no plano (assets/plano.json, campo "m").
Map<String, String> get nomesMusculos => {
  'peito': tr('Peito'),
  'ombro_frente': tr('Ombro (frente)'),
  'ombro_lado': tr('Ombro (lateral)'),
  'ombro_tras': tr('Ombro (posterior)'),
  'biceps': tr('Bíceps'),
  'triceps': tr('Tríceps'),
  'antebraco': tr('Antebraço'),
  'abdomen': tr('Abdômen'),
  'obliquos': tr('Oblíquos'),
  'quadriceps': tr('Quadríceps'),
  'adutores': tr('Adutores'),
  'gluteos': tr('Glúteos'),
  'posteriores': tr('Posterior da coxa'),
  'panturrilha': tr('Panturrilha'),
  'dorsal': tr('Dorsal (costas)'),
  'trapezio': tr('Trapézio'),
  'romboides': tr('Meio das costas'),
  'lombar': tr('Lombar'),
};

/// Boneco de frente e de costas com o músculo principal pintado forte e os secundários mais claros.
/// Desenho próprio do app, num quadro de 220×222.
class MapaMusculos extends StatelessWidget {
  final List<String> principais, secundarios;
  const MapaMusculos({super.key, required this.principais, this.secundarios = const []});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: AspectRatio(
              aspectRatio: 220 / 222,
              child: CustomPaint(painter: _MapaPainter(principais.toSet(), secundarios.toSet(), c)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final m in principais) _chip(c, nomesMusculos[m] ?? m, true),
            for (final m in secundarios) _chip(c, nomesMusculos[m] ?? m, false),
          ],
        ),
      ],
    );
  }

  Widget _chip(Cores c, String t, bool forte) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: forte ? c.accent : c.accentSoft, borderRadius: BorderRadius.circular(99)),
    child: Text(
      forte ? t : tr('{0} · ajuda', [t]),
      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: forte ? c.accentInk : c.accentDeep),
    ),
  );
}

class _MapaPainter extends CustomPainter {
  final Set<String> p, s;
  final Cores c;
  _MapaPainter(this.p, this.s, this.c);

  Color _cor(List<String> ks) {
    if (ks.any(p.contains)) return c.accent;
    if (ks.any(s.contains)) return c.accent.withValues(alpha: .4);
    return c.line;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 220, size.height / 222);
    _vista(canvas, 0, frente: true);
    _vista(canvas, 120, frente: false);
    _rotulo(canvas, tr('Frente'), 50);
    _rotulo(canvas, tr('Costas'), 170);
  }

  void _rotulo(Canvas canvas, String t, double x) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(fontSize: 10, color: c.muted, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x - tp.width / 2, 210));
  }

  void _vista(Canvas canvas, double dx, {required bool frente}) {
    canvas.save();
    canvas.translate(dx, 0);
    final corpo = Paint()..color = c.surface2;
    final borda = Paint()
      ..color = c.line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    // Silhueta
    final sil = Path()
      ..addOval(Rect.fromCircle(center: const Offset(50, 15), radius: 11))
      ..addRect(const Rect.fromLTRB(45, 24, 55, 34))
      ..addRRect(RRect.fromLTRBR(30, 32, 70, 110, const Radius.circular(12)));
    for (final m in [false, true]) {
      double x(double v) => m ? 100 - v : v;
      sil
        ..addRRect(RRect.fromLTRBR(m ? x(31) : 19, 38, m ? x(19) : 31, 84, const Radius.circular(6)))
        ..addRRect(RRect.fromLTRBR(m ? x(28) : 15, 82, m ? x(15) : 28, 116, const Radius.circular(5)))
        ..addOval(Rect.fromCircle(center: Offset(x(20), 120), radius: 4.5))
        ..addRRect(RRect.fromLTRBR(m ? x(49.5) : 32, 104, m ? x(32) : 49.5, 198, const Radius.circular(8)))
        ..addOval(Rect.fromCenter(center: Offset(x(41), 202), width: 13, height: 6));
    }
    canvas.drawPath(sil, corpo);
    canvas.drawPath(sil, borda);

    void oval(double cx, double cy, double rx, double ry, List<String> ks, {bool espelho = true}) {
      final paint = Paint()..color = _cor(ks);
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2), paint);
      if (espelho) canvas.drawOval(Rect.fromCenter(center: Offset(100 - cx, cy), width: rx * 2, height: ry * 2), paint);
    }

    void caminho(List<Offset> pts, List<String> ks, {bool espelho = true}) {
      final paint = Paint()..color = _cor(ks);
      for (final m in espelho ? [false, true] : [false]) {
        final path = Path()..moveTo(m ? 100 - pts.first.dx : pts.first.dx, pts.first.dy);
        for (final o in pts.skip(1)) {
          path.lineTo(m ? 100 - o.dx : o.dx, o.dy);
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }

    if (frente) {
      caminho([const Offset(39, 34), const Offset(47, 31), const Offset(47, 36), const Offset(33, 40)], ['trapezio']);
      oval(28, 46, 8, 9, ['ombro_frente', 'ombro_lado']);
      final peito = Paint()..color = _cor(['peito']);
      canvas.drawRRect(RRect.fromLTRBR(35, 40, 49.2, 60, const Radius.circular(7)), peito);
      canvas.drawRRect(RRect.fromLTRBR(50.8, 40, 65, 60, const Radius.circular(7)), peito);
      oval(25, 68, 5, 12, ['biceps']);
      oval(21.5, 99, 4.5, 14, ['antebraco']);
      final abd = Paint()..color = _cor(['abdomen']);
      canvas.drawRRect(RRect.fromLTRBR(42, 63, 58, 101, const Radius.circular(6)), abd);
      final sulco = Paint()
        ..color = c.surface2
        ..strokeWidth = 1.2;
      canvas.drawLine(const Offset(50, 64), const Offset(50, 100), sulco);
      for (final y in [74.0, 85.0]) {
        canvas.drawLine(Offset(43, y), Offset(57, y), sulco);
      }
      oval(37, 84, 4, 13, ['obliquos']);
      oval(41, 139, 8, 25, ['quadriceps']);
      oval(47, 127, 2.8, 12, ['adutores']);
      oval(41, 180, 5, 14, ['panturrilha']);
    } else {
      caminho([const Offset(50, 27), const Offset(64, 38), const Offset(50, 64)], ['trapezio']);
      oval(28, 46, 8, 9, ['ombro_tras', 'ombro_lado']);
      oval(25, 68, 5, 12, ['triceps']);
      oval(21.5, 99, 4.5, 14, ['antebraco']);
      caminho([const Offset(36, 48), const Offset(44, 60), const Offset(48, 92), const Offset(40, 88), const Offset(33, 64)], ['dorsal']);
      oval(44.5, 52, 3.5, 8, ['romboides']);
      final lomb = Paint()..color = _cor(['lombar']);
      canvas.drawRRect(RRect.fromLTRBR(43, 88, 57, 104, const Radius.circular(5)), lomb);
      oval(42.5, 116, 8, 9, ['gluteos']);
      oval(41, 146, 7.5, 19, ['posteriores']);
      oval(41, 180, 6, 13, ['panturrilha']);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MapaPainter o) => o.p != p || o.s != s || o.c != c;
}
