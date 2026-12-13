import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../logic/prescricao.dart';

import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'sessao_alongamento.dart';
import '../l10n/tr.dart';

/// Cardio leve com cronômetro. Meta: 20 a 30 minutos num ritmo em que dá para conversar.
class SessaoCardio extends StatefulWidget {
  final Diario s;
  final String k;
  const SessaoCardio({super.key, required this.s, required this.k});
  @override
  State<SessaoCardio> createState() => _SessaoCardioState();
}

class _SessaoCardioState extends State<SessaoCardio> {
  // Guardado em português (dado salvo); traduzido só na tela.
  static const aparelhos = [
    ('Esteira', Icons.directions_walk_rounded),
    ('Bicicleta', Icons.pedal_bike_rounded),
    ('Elíptico', Icons.directions_run_rounded),
    ('Rua', Icons.park_rounded),
  ];
  late String ap = widget.s.dia(widget.k).cardioAp ?? 'Esteira';
  late int segundos = ((widget.s.dia(widget.k).cardioMin ?? 0) * 60).round();
  Timer? _t;
  bool get rodando => _t?.isActive ?? false;

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _alternar() {
    if (rodando) {
      _t!.cancel();
      _salvar();
      setState(() {});
      return;
    }
    widget.s.alterar(widget.k, (d) {
      d.tipo ??= 'cardio';
      if (d.status == null) {
        d.status = 'comecou';
        d.inicio = agoraHM();
      }
    });
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => segundos++));
    setState(() {});
  }

  void _salvar() => widget.s.alterar(widget.k, (d) {
    d.cardioMin = (segundos / 60).roundToDouble();
    d.cardioAp = ap;
  });

  void _concluir() {
    _t?.cancel();
    widget.s.alterar(widget.k, (d) {
      d.cardioMin = (segundos / 60).roundToDouble();
      d.cardioAp = ap;
      d.tipo = 'cardio';
      d.status = 'feito';
      d.inicio ??= agoraHM();
      d.fim = agoraHM();
    });
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => SessaoAlongamento(s: widget.s, k: widget.k, depoisDoCardio: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, min = segundos ~/ 60, sg = segundos % 60;
    final cMin = rx?.cardioMin ?? 20, cMax = rx?.cardioMax ?? 30;
    final meta = (segundos / (((cMin + cMax) / 2) * 60)).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Cardio leve'), style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: espacar([
          Pequeno(tr('{0} a {1} minutos num ritmo em que dá para conversar. Depois vem o alongamento de 10 minutos.', [cMin, cMax]), muted: true),
          Secao(tr('Aparelho')),
          Row(
            children: [
              for (final (nome, ic) in aparelhos)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Cartao(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      gap: 6,
                      cor: ap == nome ? c.accentSoft : null,
                      onTap: () => setState(() => ap = nome),
                      children: [
                        Icon(ic, color: ap == nome ? c.accentDeep : c.muted),
                        Text(
                          tr(nome),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: ap == nome ? c.accentDeep : c.ink),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: SizedBox(
              width: 230,
              height: 230,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: CircularProgressIndicator(
                      value: meta,
                      strokeWidth: 14,
                      backgroundColor: c.surface2,
                      color: c.accent,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${pad(min)}:${pad(sg)}',
                        style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900, fontFeatures: [FontFeature.tabularFigures()]),
                      ),
                      Text(
                        segundos >= cMin * 60 ? tr('Meta atingida!') : tr('meta: {0}–{1} min', [cMin, cMax]),
                        style: TextStyle(color: c.muted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: _alternar,
            icon: Icon(rodando ? Icons.pause_rounded : Icons.play_arrow_rounded),
            label: Text(rodando ? tr('Pausar') : (segundos > 0 ? tr('Continuar') : tr('Iniciar'))),
          ),
          OutlinedButton(onPressed: segundos >= 60 ? _concluir : null, child: Text(tr('Concluir e ir para o alongamento'))),
          Row(
            children: [
              Expanded(child: Pequeno(tr('Fez sem cronômetro? Informe os minutos:'), muted: true)),
              SizedBox(
                width: 110,
                child: CampoSalva(
                  centro: true,
                  teclado: TextInputType.number,
                  sufixo: 'min',
                  valor: segundos > 0 ? '$min' : '',
                  onSalvar: (t) => setState(() => segundos = ((num_(t) ?? 0) * 60).round()),
                ),
              ),
            ],
          ),
        ], 14),
      ),
    );
  }
}
