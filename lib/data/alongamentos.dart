import '../l10n/tr.dart';

/// Rotina de alongamento (10 min). Cada posição: 30 s; as de um lado só são feitas dos dois lados.
class Alongamento {
  final String id, nome, alvo;
  final int segundos;
  final bool doisLados;
  final String? pose;
  final List<String> passos;
  const Alongamento(this.id, this.nome, this.alvo, this.passos, {this.segundos = 30, this.doisLados = true, this.pose});
}

List<Alongamento> get alongamentos => [
  Alongamento('quadriceps', tr('Frente da coxa'), tr('Quadríceps'), [
    tr('Em pé, apoie uma mão na parede.'),
    tr('Dobre um joelho e segure o pé atrás, perto do glúteo.'),
    tr('Joelhos juntos e quadril levemente para a frente.'),
    tr('Sinta puxar a frente da coxa, sem dor.'),
  ], pose: 'quadStretch'),
  Alongamento('posterior', tr('Trás da coxa'), tr('Posteriores'), [
    tr('Sentado no chão, uma perna esticada e a outra dobrada.'),
    tr('Coluna reta, incline o tronco à frente pelo quadril.'),
    tr('Leve as mãos em direção ao pé até sentir puxar atrás da coxa.'),
    tr('Não force a lombar arredondando as costas.'),
  ], pose: 'hamStretch'),
  Alongamento('panturrilha', tr('Panturrilha na parede'), tr('Panturrilha'), [
    tr('De frente para a parede, mãos apoiadas.'),
    tr('Uma perna atrás, esticada, calcanhar no chão.'),
    tr('Dobre o joelho da frente e leve o quadril à parede.'),
  ], pose: 'calfA'),
  Alongamento('peito', tr('Peito na parede'), tr('Peitoral'), [
    tr('De lado para a parede, braço apoiado na altura do ombro.'),
    tr('Gire o tronco devagar para o lado oposto.'),
    tr('Sinta abrir o peito e a frente do ombro.'),
  ]),
  Alongamento('ombro', tr('Ombro cruzado'), tr('Ombros'), [
    tr('Leve um braço esticado à frente do peito.'),
    tr('Com a outra mão, puxe o cotovelo em direção ao corpo.'),
    tr('Ombros relaxados, longe das orelhas.'),
  ]),
  Alongamento('quadril', tr('Quadril (afundo baixo)'), tr('Flexores do quadril'), [
    tr('Um joelho no chão e o outro pé à frente, como num afundo.'),
    tr('Tronco alto, contraia o glúteo da perna de trás.'),
    tr('Leve o quadril um pouco à frente até sentir puxar na virilha.'),
  ]),
  Alongamento('lombar', tr('Joelhos ao peito'), tr('Lombar'), [
    tr('Deitado de costas, abrace os dois joelhos.'),
    tr('Puxe-os devagar em direção ao peito.'),
    tr('Respire fundo e solte a lombar no chão.'),
  ], doisLados: false),
];
