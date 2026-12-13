import 'package:material_ui/material_ui.dart';

import '../logic/medidas.dart';
import '../logic/regras.dart';
import '../servicos/notificacoes.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/desenhos.dart';
import '../widgets/tema.dart';
import '../l10n/tr.dart';

/// Cartão de medidas corporais (fita métrica) na aba Progresso: última medida, evolução e gráfico.
class CartaoMedidas extends StatefulWidget {
  final Diario s;
  final String k;
  const CartaoMedidas({super.key, required this.s, required this.k});
  @override
  State<CartaoMedidas> createState() => _CartaoMedidasState();
}

class _CartaoMedidasState extends State<CartaoMedidas> {
  String _grafico = medidas.first.id;

  Future<void> _anotar() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FolhaMedidas(s: widget.s, k: widget.k),
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.s, k = widget.k, c = context.cores, dias = s.dias;
    final datas = diasComMedidas(dias);
    final diaDeMedir = fotoDatas(k).firstWhere((x) => x.compareTo(k) >= 0) == k;
    final hojeTem = s.dia(k).medidas.isNotEmpty;
    final pts = pontosMedida(dias, _grafico);
    final nomeGrafico = medidaPorId(_grafico)!.nome;
    return Cartao(
      children: [
        Row(
          children: [
            const IconeQuadro(Icons.straighten_rounded),
            const SizedBox(width: 12),
            Expanded(child: Titulo(tr('Medidas'), size: 18)),
            Pill(diaDeMedir ? tr('hoje é dia de medir') : tr('a cada 4 semanas'), tom: diaDeMedir && !hojeTem ? TomPill.warn : TomPill.normal),
          ],
        ),
        if (datas.isEmpty)
          Pequeno(
            tr(
              'Com uma fita métrica, meça cintura, peito, braço, coxa e quadril. A balança não mostra tudo: braço e peito crescendo com a cintura parada é sinal de músculo, não de gordura.',
            ),
            muted: true,
          )
        else ...[
          Pequeno(tr('Última medição: {0}. Toque numa medida para ver o gráfico.', [fmtData(datas.last)]), muted: true),
          for (final m in medidas) _linha(c, m),
          if (pts.length >= 2) ...[
            Sobre(tr('Evolução: {0}', [nomeGrafico])),
            GraficoLinha([for (final p in pts) (p.$1, p.$2, false)]),
          ] else if (pts.length == 1)
            Pequeno(tr('O gráfico de {0} aparece a partir da segunda medição.', [nomeGrafico.toLowerCase()]), muted: true),
        ],
        FilledButton.icon(
          onPressed: _anotar,
          icon: Icon(hojeTem ? Icons.edit_outlined : Icons.add_rounded),
          label: Text(hojeTem ? tr('Editar medidas de hoje') : tr('Anotar medidas de hoje')),
        ),
        Row(
          children: [
            Expanded(child: Pequeno(tr('Lembrar a cada 4 semanas, junto com as fotos'))),
            Switch(
              value: s.lembretes.ativo && s.lembretes.medidas,
              onChanged: (v) async {
                if (v && !s.lembretes.ativo) await Notificacoes.pedirPermissao();
                final n = Lembretes.fromJson(s.lembretes.toJson())..medidas = v;
                if (v) n.ativo = true;
                s.setLembretes(n);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _linha(Cores c, Medida m) {
    final p = pontosMedida(widget.s.dias, m.id), dif = variacaoMedida(widget.s.dias, m.id);
    final sel = m.id == _grafico;
    return Material(
      color: sel ? c.surface2 : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _grafico = m.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(m.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              if (dif != null) ...[Pill('${dif > 0 ? '+' : ''}${fmtKg(dif)} cm'), const SizedBox(width: 10)],
              Text(
                p.isEmpty ? '—' : '${fmtKg(p.last.$2)} cm',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: p.isEmpty ? c.muted : null),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Folha para anotar as medidas do dia, com a dica de como medir cada uma.
class FolhaMedidas extends StatefulWidget {
  final Diario s;
  final String k;
  const FolhaMedidas({super.key, required this.s, required this.k});
  @override
  State<FolhaMedidas> createState() => _FolhaMedidasState();
}

class _FolhaMedidasState extends State<FolhaMedidas> {
  late final Map<String, TextEditingController> _ctrl = {
    for (final m in medidas) m.id: TextEditingController(text: widget.s.dia(widget.k).medidas[m.id] != null ? fmtKg(widget.s.dia(widget.k).medidas[m.id]) : ''),
  };
  String? _erro;

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _salvar() {
    final novas = <String, double>{};
    for (final m in medidas) {
      final t = _ctrl[m.id]!.text;
      if (t.trim().isEmpty) continue;
      final v = num_(t);
      if (!medidaValida(v)) {
        setState(() => _erro = tr('Confira {0}: digite em centímetros, por exemplo 84,5.', [m.nome.toLowerCase()]));
        return;
      }
      novas[m.id] = (v! * 10).round() / 10;
    }
    widget.s.alterar(widget.k, (d) => d.medidas = novas);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: espacar([
            Titulo(tr('Medidas de {0}', [fmtData(widget.k)]), size: 20),
            Nota(
              tr(
                'Fita justa na pele, sem apertar. Meça de manhã, antes de comer e antes de treinar, sempre do mesmo lado. Pode deixar em branco o que não quiser medir.',
              ),
              icone: Icons.info_outline_rounded,
            ),
            for (final m in medidas)
              TextField(
                controller: _ctrl[m.id],
                keyboardType: tecladoDecimal,
                decoration: InputDecoration(labelText: m.nome, hintText: tr('Ex.: 84,5'), suffixText: 'cm', helperText: m.comoMedir, helperMaxLines: 2),
              ),
            if (_erro != null) Nota(_erro!, aviso: true),
            FilledButton(onPressed: _salvar, child: Text(tr('Salvar medidas'))),
          ], 14),
        ),
      ),
    ),
  );
}
