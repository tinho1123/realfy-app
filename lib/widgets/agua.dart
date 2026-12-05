import 'package:material_ui/material_ui.dart';

import '../logic/agua.dart';
import '../state/diario.dart';
import 'comuns.dart';
import 'tema.dart';

/// Controle de água do dia: quanto já bebeu, a meta e botões de +1 copo / +1 garrafa.
class CartaoAgua extends StatelessWidget {
  final Diario s;
  final String k;
  const CartaoAgua({super.key, required this.s, required this.k});

  void _somar(int ml) => s.alterar(k, (d) => d.aguaMl = (d.aguaMl + ml).clamp(0, 10000));

  @override
  Widget build(BuildContext context) {
    final c = context.cores, ml = s.dia(k).aguaMl, meta = metaAguaDia(s.dias, k);
    final faltaCopos = ((meta - ml) / copoMl).ceil();
    return Cartao(
      children: [
        Row(
          children: [
            const IconeQuadro(Icons.water_drop_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Sobre('Água hoje'),
                  const SizedBox(height: 2),
                  Titulo('${fmtLitros(ml)} de ${fmtLitros(meta)}', size: 20),
                  const SizedBox(height: 2),
                  Pequeno(
                    faltaCopos > 0 ? 'Faltam $faltaCopos ${faltaCopos == 1 ? 'copo' : 'copos'} de 250 ml' : 'Meta batida!',
                    muted: true,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Tirar 1 copo',
              onPressed: ml > 0 ? () => _somar(-copoMl) : null,
              icon: Icon(Icons.remove_circle_outline_rounded, color: c.muted),
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(value: (ml / meta).clamp(0, 1), minHeight: 8, backgroundColor: c.surface2, color: c.accent),
        ),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _somar(copoMl),
                icon: const Icon(Icons.local_drink_outlined, size: 18),
                label: const Text('+1 copo'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _somar(500),
                icon: const Icon(Icons.water_drop_outlined, size: 18),
                label: const Text('+500 ml'),
              ),
            ),
          ],
        ),
        const Pequeno('Meta: 35 ml por kg do seu peso, mais 500 ml em dia de treino. Chá, café e suco também contam.', muted: true),
      ],
    );
  }
}
