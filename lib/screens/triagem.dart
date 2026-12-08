import 'package:material_ui/material_ui.dart';

import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../models/perfil.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';

/// Avaliação inicial: objetivo, corpo, rotina e saúde. No fim mostra o plano calculado.
class Triagem extends StatefulWidget {
  final Diario s;
  final VoidCallback? aoConcluir;
  const Triagem({super.key, required this.s, this.aoConcluir});
  @override
  State<Triagem> createState() => _TriagemState();
}

class _TriagemState extends State<Triagem> {
  static const _passos = 5;
  final _pg = PageController();
  int _i = 0;

  late final Perfil? _antes = widget.s.perfil;
  late String? _objetivo = _antes?.objetivo;
  late String _sexo = _antes?.sexo ?? 'm';
  late final _idade = TextEditingController(text: _antes?.idade.toString() ?? '');
  late final _peso = TextEditingController(text: _pesoInicial == null ? '' : fmtKg(_pesoInicial));
  late final double? _pesoInicial = _antes?.pesoKg ?? ultimoPeso(widget.s.dias)?.$2;
  late final _altura = TextEditingController(text: _antes?.alturaCm.toString() ?? '');
  late String? _exp = _antes?.experiencia;
  late int _dias = _antes?.dias ?? 3;
  late String _local = _antes?.local ?? 'academia';
  late String _atividade = _antes?.atividade ?? 'sentado';
  late final Map<int, bool?> _saude = _antes == null
      ? {}
      : {for (var i = 0; i < perguntasSaude.length + (_antes.sexo == 'f' ? 1 : 0); i++) i: _antes.saudeSim.contains(i)};

  int get _nPerguntas => perguntasSaude.length + (_sexo == 'f' ? 1 : 0);
  int? get _idadeV => int.tryParse(_idade.text.trim());
  double? get _pesoV => double.tryParse(_peso.text.trim().replaceAll(',', '.'));
  int? get _alturaV => int.tryParse(_altura.text.trim());

  bool get _corpoOk {
    final i = _idadeV, p = _pesoV, a = _alturaV;
    return i != null && i >= 14 && i <= 90 && p != null && p >= 30 && p <= 250 && a != null && a >= 120 && a <= 230;
  }

  bool get _valido => switch (_i) {
    0 => _objetivo != null,
    1 => _corpoOk,
    2 => _exp != null,
    3 => [for (var i = 0; i < _nPerguntas; i++) _saude[i]].every((x) => x != null),
    _ => _corpoOk && _objetivo != null && _exp != null && [for (var i = 0; i < _nPerguntas; i++) _saude[i]].every((x) => x != null),
  };

  Perfil get _perfil => Perfil(
    objetivo: _objetivo!,
    sexo: _sexo,
    idade: _idadeV!,
    pesoKg: _pesoV!,
    alturaCm: _alturaV!,
    experiencia: _exp!,
    dias: _dias,
    local: _local,
    atividade: _atividade,
    saudeSim: [
      for (var i = 0; i < _nPerguntas; i++)
        if (_saude[i] == true) i,
    ],
    inicio: _antes?.inicio ?? hoje(),
  );

  void _ir(int i) {
    FocusScope.of(context).unfocus();
    _pg.animateToPage(i, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  void _concluir() {
    widget.s.setPerfil(_perfil);
    widget.aoConcluir?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, ultimo = _i == _passos - 1;
    return Scaffold(
      backgroundColor: c.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 20, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    tooltip: 'Voltar',
                    onPressed: _i == 0 ? (widget.aoConcluir != null && _antes != null ? () => Navigator.maybePop(context) : null) : () => _ir(_i - 1),
                  ),
                  Expanded(child: Barra((_i + 1) / _passos, altura: 6)),
                  const SizedBox(width: 14),
                  Pequeno('${_i + 1} de $_passos', muted: true),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pg,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _i = i),
                children: [
                  _objetivoPg(c),
                  _corpoPg(c),
                  _rotinaPg(c),
                  _saudePg(c),
                  if (_corpoOk && _objetivo != null && _exp != null) _resultadoPg(c) else const SizedBox(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: !_valido ? null : (ultimo ? _concluir : () => _ir(_i + 1)),
                  child: Text(ultimo ? 'Começar meu plano' : (_i == _passos - 2 ? 'Ver meu plano' : 'Continuar')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pagina(Cores c, String titulo, String sub, List<Widget> filhos) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
    children: [
      Titulo(titulo, size: 26),
      const SizedBox(height: 8),
      Text(sub, style: TextStyle(fontSize: 15, height: 1.45, color: c.muted)),
      const SizedBox(height: 22),
      ...espacar(filhos, 12),
    ],
  );

  Widget _opcao(Cores c, {required IconData icone, required String titulo, required String texto, required bool sel, required VoidCallback onTap}) =>
      AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: sel ? c.accentSoft : c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: sel ? c.accent : c.line, width: sel ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => setState(onTap),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                IconeQuadro(icone, fundo: sel ? c.accent : c.surface2, cor: sel ? c.accentInk : c.accentDeep),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [Titulo(titulo, size: 16.5), const SizedBox(height: 2), Pequeno(texto, muted: true)],
                  ),
                ),
                Icon(sel ? Icons.check_circle_rounded : Icons.circle_outlined, color: sel ? c.accent : c.line),
              ],
            ),
          ),
        ),
      );

  Widget _objetivoPg(Cores c) => _pagina(c, 'Qual é o seu objetivo?', 'O treino, as repetições, o cardio e a alimentação mudam conforme o que você quer.', [
    _opcao(
      c,
      icone: Icons.fitness_center_rounded,
      titulo: 'Ganhar massa muscular',
      texto: 'Mais músculo e força. Séries de 8 a 12 repetições e um pouco mais de comida.',
      sel: _objetivo == 'massa',
      onTap: () => _objetivo = 'massa',
    ),
    _opcao(
      c,
      icone: Icons.local_fire_department_rounded,
      titulo: 'Perder gordura',
      texto: 'Emagrecer mantendo os músculos. Mais repetições, mais cardio e déficit calórico.',
      sel: _objetivo == 'emagrecer',
      onTap: () => _objetivo = 'emagrecer',
    ),
    _opcao(
      c,
      icone: Icons.favorite_rounded,
      titulo: 'Saúde e disposição',
      texto: 'Mais energia, coração forte e menos dores. Treino moderado e constante.',
      sel: _objetivo == 'saude',
      onTap: () => _objetivo = 'saude',
    ),
  ]);

  Widget _campo(TextEditingController t, String rotulo, String sufixo, {bool decimal = false}) => TextField(
    controller: t,
    keyboardType: decimal ? tecladoDecimal : TextInputType.number,
    onChanged: (_) => setState(() {}),
    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    decoration: InputDecoration(labelText: rotulo, suffixText: sufixo),
  );

  Widget _corpoPg(Cores c) => _pagina(c, 'Sobre você', 'Usamos esses dados para calcular calorias, proteína e o ponto de partida do treino.', [
    Segmentos(opcoes: const [('m', 'Homem'), ('f', 'Mulher')], valor: _sexo, onChanged: (v) => setState(() => _sexo = v)),
    _campo(_idade, 'Idade', 'anos'),
    Row(
      children: [
        Expanded(child: _campo(_peso, 'Peso', 'kg', decimal: true)),
        const SizedBox(width: 12),
        Expanded(child: _campo(_altura, 'Altura', 'cm')),
      ],
    ),
    if ((_idadeV ?? 18) < 18) const Nota('Menores de 18 anos devem treinar com acompanhamento de um profissional.', aviso: true),
    if (!_corpoOk && _idade.text.isNotEmpty && _peso.text.isNotEmpty && _altura.text.isNotEmpty)
      const Pequeno('Confira os valores: idade de 14 a 90, peso de 30 a 250 kg e altura de 120 a 230 cm.', muted: true),
  ]);

  Widget _rotinaPg(Cores c) => _pagina(c, 'Sua rotina', 'Assim o plano cabe na sua semana e começa no nível certo.', [
    const Secao('Experiência com musculação'),
    _opcao(c, icone: Icons.emoji_people_rounded, titulo: 'Nunca treinei', texto: 'Começo do zero', sel: _exp == 'nunca', onTap: () => _exp = 'nunca'),
    _opcao(
      c,
      icone: Icons.directions_walk_rounded,
      titulo: 'Menos de 6 meses',
      texto: 'Já conheço alguns aparelhos',
      sel: _exp == 'iniciante',
      onTap: () => _exp = 'iniciante',
    ),
    _opcao(
      c,
      icone: Icons.directions_run_rounded,
      titulo: '6 meses ou mais',
      texto: 'Treino com regularidade',
      sel: _exp == 'intermediario',
      onTap: () => _exp = 'intermediario',
    ),
    const SizedBox(height: 6),
    const Secao('Onde você vai treinar?'),
    Segmentos(opcoes: const [('academia', 'Academia'), ('casa', 'Em casa')], valor: _local, onChanged: (v) => setState(() => _local = v)),
    Pequeno(
      _local == 'casa'
          ? 'Em casa, sem equipamento: peso do corpo, uma mochila com livros e garrafas de água. Nada de barra ou apoio improvisado.'
          : 'Treinos com aparelhos, halteres e barras. Nos dias em que não der para ir, dá para trocar por um treino em casa.',
      muted: true,
    ),
    const SizedBox(height: 6),
    const Secao('Quantos dias por semana você pode treinar?'),
    Wrap(
      spacing: 8,
      children: [for (var d = 2; d <= 6; d++) ChoiceChip(label: Text('$d dias'), selected: _dias == d, onSelected: (_) => setState(() => _dias = d))],
    ),
    Pequeno(_resumoDias(_dias), muted: true),
    const SizedBox(height: 6),
    const Secao('Fora do treino, seu dia é…'),
    Segmentos(
      opcoes: const [('sentado', 'Sentado'), ('em_pe', 'Em pé'), ('ativo', 'Ativo')],
      valor: _atividade,
      onChanged: (v) => setState(() => _atividade = v),
    ),
  ]);

  String _resumoDias(int d) {
    final s = semanaPara(d, casa: _local == 'casa'), m = s.values.where(isMusc).length, cd = s.values.where((t) => t == 'cardio').length;
    return '$m dias de musculação${cd > 0 ? ' e $cd de cardio' : ''}. Para começar, musculação fica em até 3 dias: assim o corpo recupera entre os treinos.';
  }

  Widget _saudePg(Cores c) =>
      _pagina(c, 'Sua saúde', 'Perguntas rápidas de segurança, usadas por profissionais antes de começar um treino. Responda com sinceridade.', [
        for (var i = 0; i < _nPerguntas; i++)
          Cartao(
            padding: const EdgeInsets.all(14),
            children: [
              Text(i < perguntasSaude.length ? perguntasSaude[i] : perguntaGestante, style: TextStyle(fontSize: 15, height: 1.35, color: c.ink)),
              Segmentos<bool?>(opcoes: const [(false, 'Não'), (true, 'Sim')], valor: _saude[i], onChanged: (v) => setState(() => _saude[i] = v)),
            ],
          ),
      ]);

  Widget _resultadoPg(Cores c) {
    final p = _perfil, r = prescrever(p);
    const dn = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];
    return _pagina(c, 'Seu plano está pronto', '${nomesObjetivo[p.objetivo]} · ${p.dias} dias por semana${p.emCasa ? ' · em casa' : ''}', [
      if (r.liberacao)
        const Nota(
          'Você respondeu "sim" em alguma pergunta de saúde. Antes de treinar, passe por um médico e leve este plano. Até lá, o app deixa o treino no nível mais leve: poucas séries e longe da falha.',
          aviso: true,
          icone: Icons.medical_services_outlined,
        ),
      Cartao(
        children: [
          const Titulo('Sua semana', size: 17),
          Row(
            children: [
              for (var i = 1; i <= 7; i++)
                Expanded(child: Column(children: [Pequeno(dn[i % 7], muted: true), const SizedBox(height: 6), _diaBolha(c, r.semana[i % 7]!)])),
            ],
          ),
        ],
      ),
      Cartao(
        children: [
          const Titulo('Musculação', size: 17),
          Linha3([
            Metrica(icone: Icons.repeat_rounded, valor: '${r.series}', rotulo: 'séries'),
            Metrica(icone: Icons.tag_rounded, valor: '${r.repMin}–${r.repMax}', rotulo: 'repetições'),
            Metrica(icone: Icons.timer_outlined, valor: r.objetivo == 'massa' ? '90s–2m' : r.descansoTxt, rotulo: 'descanso'),
          ]),
          if (r.iniciante)
            Pequeno('Nas 2 primeiras semanas, ${r.series - 1 < 2 ? 2 : r.series - 1} séries por exercício para o corpo se adaptar.', muted: true),
          Pequeno(
            p.emCasa
                ? 'Treinos em casa sem equipamento (Casa A, B e C). Cada exercício tem a sua faixa de repetições; quando você bater o topo, o app sugere a versão mais difícil ou mais peso na mochila.'
                : 'O peso de cada exercício é calculado no primeiro treino: você faz uma série de teste e o app acha a carga certa para você. Depois ele sobe a carga quando você bater o topo da faixa.',
            muted: true,
          ),
        ],
      ),
      Cartao(
        children: [
          const Titulo('Cardio', size: 17),
          Text(
            r.diasCardio > 0
                ? '${r.diasCardio}× por semana, ${r.cardioMin} a ${r.cardioMax} min, num ritmo em que dá para conversar.'
                : 'Nos dias de musculação, ${p.objetivo == 'emagrecer' ? '15 a 20' : '10'} min de ${p.emCasa ? 'caminhada rápida' : 'esteira ou bike'} no fim do treino.',
          ),
        ],
      ),
      Cartao(
        children: [
          const Titulo('Alimentação', size: 17),
          Linha3([
            Metrica(icone: Icons.local_fire_department_outlined, valor: '${r.kcal}', rotulo: 'kcal por dia'),
            Metrica(icone: Icons.egg_alt_outlined, valor: '${r.protMin}–${r.protMax}', rotulo: 'g de proteína'),
            Metrica(icone: Icons.water_drop_outlined, valor: fmtKg(r.aguaL), rotulo: 'litros de água'),
          ]),
          Pequeno(
            'IMC ${r.imc.toStringAsFixed(1).replaceAll('.', ',')} (${r.imcTxt}). Calorias estimadas pela fórmula de Mifflin-St Jeor${p.objetivo == 'massa' ? ' com 10% a mais' : (p.objetivo == 'emagrecer' ? ' com 20% a menos' : '')}. É uma estimativa: ajuste pelo seu peso nas próximas semanas. Para um plano alimentar completo, procure um nutricionista.',
            muted: true,
          ),
        ],
      ),
    ]);
  }

  Widget _diaBolha(Cores c, String t) {
    final musc = isMusc(t), cardio = t == 'cardio';
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: musc ? c.accent : (cardio ? c.accentSoft : c.surface2), shape: BoxShape.circle),
      child: musc
          ? Text(
              siglaTipo(t),
              style: TextStyle(fontWeight: FontWeight.w800, color: c.accentInk),
            )
          : Icon(cardio ? Icons.favorite_rounded : Icons.bedtime_outlined, size: 16, color: cardio ? c.accentDeep : c.muted),
    );
  }
}
