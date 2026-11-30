/// Rotina de alongamento (10 min). Cada posição: 30 s; as de um lado só são feitas dos dois lados.
class Alongamento {
  final String id, nome, alvo;
  final int segundos;
  final bool doisLados;
  final String? pose;
  final List<String> passos;
  const Alongamento(this.id, this.nome, this.alvo, this.passos, {this.segundos = 30, this.doisLados = true, this.pose});
}

const alongamentos = [
  Alongamento('quadriceps', 'Frente da coxa', 'Quadríceps', [
    'Em pé, apoie uma mão na parede.',
    'Dobre um joelho e segure o pé atrás, perto do glúteo.',
    'Joelhos juntos e quadril levemente para a frente.',
    'Sinta puxar a frente da coxa, sem dor.',
  ], pose: 'quadStretch'),
  Alongamento('posterior', 'Trás da coxa', 'Posteriores', [
    'Sentado no chão, uma perna esticada e a outra dobrada.',
    'Coluna reta, incline o tronco à frente pelo quadril.',
    'Leve as mãos em direção ao pé até sentir puxar atrás da coxa.',
    'Não force a lombar arredondando as costas.',
  ], pose: 'hamStretch'),
  Alongamento('panturrilha', 'Panturrilha na parede', 'Panturrilha', [
    'De frente para a parede, mãos apoiadas.',
    'Uma perna atrás, esticada, calcanhar no chão.',
    'Dobre o joelho da frente e leve o quadril à parede.',
  ], pose: 'calfA'),
  Alongamento('peito', 'Peito na parede', 'Peitoral', [
    'De lado para a parede, braço apoiado na altura do ombro.',
    'Gire o tronco devagar para o lado oposto.',
    'Sinta abrir o peito e a frente do ombro.',
  ]),
  Alongamento('ombro', 'Ombro cruzado', 'Ombros', [
    'Leve um braço esticado à frente do peito.',
    'Com a outra mão, puxe o cotovelo em direção ao corpo.',
    'Ombros relaxados, longe das orelhas.',
  ]),
  Alongamento('quadril', 'Quadril (afundo baixo)', 'Flexores do quadril', [
    'Um joelho no chão e o outro pé à frente, como num afundo.',
    'Tronco alto, contraia o glúteo da perna de trás.',
    'Leve o quadril um pouco à frente até sentir puxar na virilha.',
  ]),
  Alongamento('lombar', 'Joelhos ao peito', 'Lombar', [
    'Deitado de costas, abrace os dois joelhos.',
    'Puxe-os devagar em direção ao peito.',
    'Respire fundo e solte a lombar no chão.',
  ], doisLados: false),
];
