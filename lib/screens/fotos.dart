import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../logic/regras.dart';
import '../servicos/fotos.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';
import '../l10n/tr.dart';

/// Miniatura de uma foto salva (ou um espaço vazio com ícone).
class FotoSalva extends StatelessWidget {
  final String? nome;
  final double altura;
  final IconData vazio;
  const FotoSalva({super.key, this.nome, this.altura = 150, this.vazio = Icons.add_a_photo_outlined});

  @override
  Widget build(BuildContext context) {
    final c = context.cores;
    Widget caixa(Widget filho) => ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(height: altura, width: double.infinity, color: c.surface2, child: filho),
    );
    if (nome == null) return caixa(Icon(vazio, color: c.muted, size: 30));
    return FutureBuilder<File?>(
      future: Fotos.arquivo(nome!),
      builder: (_, snap) => caixa(
        snap.data == null
            ? Icon(Icons.image_not_supported_outlined, color: c.muted)
            : Image.file(snap.data!, fit: BoxFit.cover, width: double.infinity, height: altura),
      ),
    );
  }
}

/// Cartão de fotos na aba Corpo: tira as 3 fotos do dia e abre a comparação.
class CartaoFotos extends StatelessWidget {
  final Diario s;
  final String k;
  const CartaoFotos({super.key, required this.s, required this.k});

  List<String> get _comFotos => (s.dias.keys.where((x) => s.dias[x]!.fotosArq.isNotEmpty).toList()..sort());

  Future<void> _tirar(BuildContext context, String pose) async {
    if (!Fotos.disponivel) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('As fotos funcionam no app do celular.'))));
      return;
    }
    final galeria = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(tr('Tirar foto agora')), onTap: () => Navigator.pop(ctx, false)),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr('Escolher da galeria')),
              onTap: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      ),
    );
    if (galeria == null) return;
    try {
      final nome = await Fotos.capturar(k, pose, galeria: galeria);
      if (nome == null) return;
      final antigo = s.dia(k).fotosArq[pose];
      s.alterar(k, (d) {
        d.fotosArq[pose] = nome;
        if (Fotos.poses.every((p) => d.fotosArq.containsKey(p.$1))) d.fotos = true;
      });
      if (antigo != null && antigo != nome) await Fotos.apagar(antigo);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Não consegui abrir a câmera. Confira a permissão do Realfy.'))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = s.dia(k), datas = _comFotos;
    final prox = fotoDatas(k).firstWhere((x) => x.compareTo(k) >= 0);
    final diaDeFoto = prox == k;
    return Cartao(
      children: [
        Row(
          children: [
            const IconeQuadro(Icons.photo_camera_outlined),
            const SizedBox(width: 12),
            Expanded(child: Titulo(tr('Fotos de evolução'), size: 18)),
            Pill(diaDeFoto ? tr('hoje é dia de foto') : tr('a cada 4 semanas'), tom: diaDeFoto ? TomPill.warn : TomPill.normal),
          ],
        ),
        if (!diaDeFoto)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: tr('Próximas fotos: ')),
                TextSpan(
                  text: fmtDiaLongo(prox),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        Pequeno(d.fotosArq.isEmpty ? tr('Toque em cada quadro para tirar a foto de hoje.') : tr('Fotos de hoje. Toque para refazer.'), muted: true),
        Row(
          children: [
            for (final (pose, rotulo) in Fotos.poses) ...[
              if (pose != 'frente') const SizedBox(width: 8),
              Expanded(
                child: GestureDetector(
                  onTap: () => _tirar(context, pose),
                  child: Column(
                    children: [
                      FotoSalva(nome: d.fotosArq[pose], altura: 130),
                      const SizedBox(height: 6),
                      Pequeno(rotulo, muted: true),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        Pequeno(
          tr('Mesma luz, mesmo lugar, de manhã e em jejum. Celular na altura do peito, a uns 2 metros. As fotos ficam só no seu celular.'),
          muted: true,
        ),
        if (datas.length >= 2)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TelaComparar(s: s))),
              icon: const Icon(Icons.compare_rounded),
              label: Text(tr('Comparar evolução')),
            ),
          )
        else if (datas.isNotEmpty)
          Pequeno(tr('Já tem fotos de {0}. A comparação aparece quando houver fotos de duas datas.', [datas.map(fmtData).join(', ')]), muted: true),
        if (d.fotosArq.isEmpty && diaDeFoto && !d.fotos)
          TextButton(onPressed: () => s.alterar(k, (x) => x.fotos = true), child: Text(tr('Tirei com a câmera do celular'))),
      ],
    );
  }
}

/// Compara duas datas lado a lado, por pose.
class TelaComparar extends StatefulWidget {
  final Diario s;
  const TelaComparar({super.key, required this.s});
  @override
  State<TelaComparar> createState() => _TelaCompararState();
}

class _TelaCompararState extends State<TelaComparar> {
  late final List<String> _datas = (widget.s.dias.keys.where((x) => widget.s.dias[x]!.fotosArq.isNotEmpty).toList()..sort());
  late String _antes = _datas.first, _depois = _datas.last;
  String _pose = 'frente';

  Widget _seletor(String rotulo, String valor, ValueChanged<String> onChanged) => Expanded(
    child: DropdownButtonFormField<String>(
      initialValue: valor,
      decoration: InputDecoration(labelText: rotulo),
      items: [for (final d in _datas) DropdownMenuItem(value: d, child: Text(fmtData(d)))],
      onChanged: (v) => setState(() => onChanged(v!)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dias = widget.s.dias;
    final semanas = (diffDays(_antes, _depois) / 7).round();
    return Scaffold(
      appBar: AppBar(title: Text(tr('Comparar fotos'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: espacar([
          Segmentos<String>(opcoes: Fotos.poses, valor: _pose, onChanged: (v) => setState(() => _pose = v)),
          Row(children: [_seletor(tr('Antes'), _antes, (v) => _antes = v), const SizedBox(width: 12), _seletor(tr('Depois'), _depois, (v) => _depois = v)]),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FotoSalva(nome: dias[_antes]?.fotosArq[_pose], altura: 320, vazio: Icons.hide_image_outlined),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FotoSalva(nome: dias[_depois]?.fotosArq[_pose], altura: 320, vazio: Icons.hide_image_outlined),
              ),
            ],
          ),
          if (semanas > 0) Center(child: Pill(tr('{0} {1} de diferença', [semanas, semanas == 1 ? 'semana' : 'semanas']), tom: TomPill.ok)),
          _pesos(dias),
        ], 16),
      ),
    );
  }

  Widget _pesos(Map dias) {
    String? peso(String k) {
      final ks = dias.keys.where((x) => '$x'.compareTo(k) <= 0 && dias[x]!.pesoKg != null).toList()..sort();
      return ks.isEmpty ? null : '${fmtKg(dias[ks.last]!.pesoKg)} kg';
    }

    final a = peso(_antes), b = peso(_depois);
    if (a == null && b == null) return const SizedBox();
    return Pequeno(tr('Peso mais próximo: {0} → {1}', [a ?? '—', b ?? '—']), muted: true);
  }
}
