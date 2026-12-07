import 'package:material_ui/material_ui.dart';

import '../logic/prescricao.dart';
import '../logic/regras.dart';
import '../logic/resumo_semanal.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/agua.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import 'perfil.dart';
import 'resumo_semanal.dart';
import 'treino.dart';

/// Aba Início: saudação, treino de hoje e resumo do dia.
class TelaInicio extends StatelessWidget {
  final Diario s;
  final String k;
  final void Function(int aba) irPara;
  const TelaInicio({super.key, required this.s, required this.k, required this.irPara});

  String _saudacao() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Bom dia' : (h < 18 ? 'Boa tarde' : 'Boa noite');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, d = s.dia(k), tipo = tipoDo(s.dias, k), p = d.proteina, peso = ultimoPeso(s.dias);
    final semana = semanaCiclo(k).clamp(1, 99);
    final dom = domingoDaSemana(k), resumo = resumoSemanal(s.dias, dom);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: espacar([
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fmtDiaLongo(k),
                    style: TextStyle(fontSize: 13.5, color: c.muted, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Titulo('${_saudacao()}, ${s.primeiroNome.isEmpty ? 'atleta' : s.primeiroNome}!', size: 26),
                ],
              ),
            ),
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaPerfil(s: s))),
              child: CircleAvatar(
                radius: 23,
                backgroundColor: c.accentSoft,
                child: Text(
                  s.primeiroNome.isEmpty ? '?' : s.primeiroNome[0].toUpperCase(),
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.accentDeep),
                ),
              ),
            ),
          ],
        ),
        _cartaoTreino(context, c, d.status, tipo),
        Linha3([
          Metrica(icone: Icons.egg_alt_outlined, valor: '$p g', rotulo: 'proteína de $protMin g', progresso: p / protMin, onTap: () => irPara(2)),
          Metrica(icone: Icons.bedtime_outlined, valor: fmtH(d.sonoHoras), rotulo: 'sono esta noite', onTap: () => irPara(3)),
          Metrica(
            icone: Icons.monitor_weight_outlined,
            valor: peso != null ? fmtKg(peso.$2) : '—',
            rotulo: peso != null ? 'kg em ${fmtData(peso.$1)}' : 'peso',
            onTap: () => irPara(3),
          ),
        ]),
        CartaoAgua(s: s, k: k),
        Secao(
          'Sua semana',
          acao: TextButton(onPressed: () => _abrirResumo(context, dom), child: const Text('Ver resumo')),
        ),
        Cartao(
          onTap: () => _abrirResumo(context, dom),
          children: [
            Row(
              children: [
                Expanded(child: _anel(c, resumo.musFeitos, resumo.musMeta, 'Musculação')),
                Expanded(child: _anel(c, resumo.carFeitos, resumo.carMeta, 'Cardio')),
                Expanded(child: _anelTexto(c, 'Semana $semana', 'do ciclo de 8')),
              ],
            ),
            Pequeno('${rirTexto(k)[0].toUpperCase()}${rirTexto(k).substring(1)} nas séries desta semana.', muted: true),
          ],
        ),
        if (rx?.liberacao == true)
          const Nota(
            'Pela sua avaliação de saúde, passe por um médico antes de treinar pesado. Até lá, o treino fica no nível mais leve.',
            aviso: true,
            icone: Icons.medical_services_outlined,
          ),
        if (diaSemana(k) == 1 && d.pesoKg == null)
          Cartao(
            onTap: () => irPara(3),
            children: [
              Row(
                children: [
                  const IconeQuadro(Icons.monitor_weight_outlined),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [Titulo('Pesagem de segunda', size: 16), Pequeno('Em jejum, ao acordar. Toque para registrar.', muted: true)],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.muted),
                ],
              ),
            ],
          ),
      ], 16),
    );
  }

  void _abrirResumo(BuildContext context, String dom) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => TelaResumoSemanal(s: s, domingo: dom),
    ),
  );

  Widget _cartaoTreino(BuildContext context, Cores c, String? status, String tipo) {
    final info = infoTipo(tipo);
    final feito = status == 'feito';
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: feito ? [c.accentDeep, c.accentDeep] : const [Color(0xFF1DB954), Color(0xFF0B7A3B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Sobre(feito ? 'Treino concluído' : 'Treino de hoje', cor: Colors.white70),
              const Spacer(),
              Icon(info.icone, color: Colors.white, size: 26),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            info.nome,
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: -.5),
          ),
          const SizedBox(height: 4),
          Text(info.sub, style: const TextStyle(color: Colors.white70, fontSize: 14)),
          const SizedBox(height: 16),
          if (tipo != 'descanso')
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0B6B32)),
              onPressed: () => irPara(1),
              icon: Icon(feito ? Icons.check_circle : Icons.play_arrow_rounded),
              label: Text(feito ? 'Ver treino' : (status == 'comecou' ? 'Continuar treino' : 'Começar treino')),
            )
          else
            const Text(
              'Dia de recuperar. Caminhada leve está liberada.',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }

  Widget _anel(Cores c, int v, int total, String rot) => Column(
    children: [
      SizedBox(
        width: 58,
        height: 58,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: total == 0 ? 0 : v / total,
                strokeWidth: 6,
                backgroundColor: c.surface2,
                color: c.accent,
                strokeCap: StrokeCap.round,
              ),
            ),
            Text('$v/$total', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Text(
        rot,
        style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w600),
      ),
    ],
  );

  Widget _anelTexto(Cores c, String a, String b) => Column(
    children: [
      SizedBox(
        height: 58,
        child: Center(
          child: Text(
            a.split(' ').last,
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: c.accentDeep),
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'semana do ciclo',
        style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
