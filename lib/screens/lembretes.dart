import 'package:material_ui/material_ui.dart';

import '../servicos/notificacoes.dart';
import '../state/diario.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';

/// Cartão de lembretes no Perfil: liga/desliga cada aviso e ajusta os horários.
class CartaoLembretes extends StatelessWidget {
  final Diario s;
  const CartaoLembretes({super.key, required this.s});

  @override
  Widget build(BuildContext context) {
    final c = context.cores, l = s.lembretes;
    void mudar(void Function(Lembretes x) fn) {
      final n = Lembretes.fromJson(l.toJson());
      fn(n);
      s.setLembretes(n);
    }

    Future<void> hora(String atual, void Function(Lembretes x, String h) fn) async {
      final p = atual.split(':');
      final t = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])),
      );
      if (t != null) mudar((x) => fn(x, '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}'));
    }

    Widget linha(IconData icone, String titulo, String sub, bool valor, void Function(bool) onChanged, {String? horario, VoidCallback? onHora}) =>
        Row(
          children: [
            IconeQuadro(icone, tam: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.ink),
                  ),
                  Pequeno(sub, muted: true),
                ],
              ),
            ),
            if (horario != null)
              TextButton(
                onPressed: l.ativo && valor ? onHora : null,
                child: Text(horario, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            Switch(value: valor, onChanged: l.ativo ? onChanged : null),
          ],
        );

    return Cartao(
      children: [
        Row(
          children: [
            const Expanded(child: Titulo('Lembretes no celular', size: 16)),
            Switch(
              value: l.ativo,
              onChanged: (v) async {
                if (v) await Notificacoes.pedirPermissao();
                mudar((x) => x.ativo = v);
              },
            ),
          ],
        ),
        linha(
          Icons.fitness_center_rounded,
          'Treino do dia',
          'Musculação ou cardio, conforme a sua semana',
          l.academia,
          (v) => mudar((x) => x.academia = v),
          horario: l.horaAcademia,
          onHora: () => hora(l.horaAcademia, (x, h) => x.horaAcademia = h),
        ),
        linha(
          Icons.bedtime_outlined,
          'Hora de dormir',
          'Todos os dias',
          l.dormir,
          (v) => mudar((x) => x.dormir = v),
          horario: l.horaDormir,
          onHora: () => hora(l.horaDormir, (x, h) => x.horaDormir = h),
        ),
        linha(
          Icons.monitor_weight_outlined,
          'Pesagem de segunda',
          'Em jejum',
          l.pesagem,
          (v) => mudar((x) => x.pesagem = v),
          horario: l.horaPesagem,
          onHora: () => hora(l.horaPesagem, (x, h) => x.horaPesagem = h),
        ),
        linha(Icons.water_drop_outlined, 'Beber água', 'De 2 em 2 horas, das 10h às 18h', l.agua, (v) => mudar((x) => x.agua = v)),
        linha(Icons.photo_camera_outlined, 'Fotos de progresso', 'A cada 4 semanas, às 9h', l.fotos, (v) => mudar((x) => x.fotos = v)),
        linha(Icons.straighten_rounded, 'Medidas corporais', 'A cada 4 semanas, junto com as fotos', l.medidas, (v) => mudar((x) => x.medidas = v)),
        linha(Icons.timer_outlined, 'Fim do descanso', 'Avisa mesmo com a tela bloqueada', l.descanso, (v) => mudar((x) => x.descanso = v)),
        const Pequeno('Se os avisos não aparecerem, libere as notificações do Realfy nas configurações do Android.', muted: true),
      ],
    );
  }
}
