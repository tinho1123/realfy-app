import 'package:material_ui/material_ui.dart';

import '../servicos/denuncia.dart';
import '../util/datas.dart';
import 'comuns.dart';
import '../l10n/tr.dart';

/// Abre a janela "Denunciar resposta", envia e mostra o resultado num aviso.
Future<void> denunciarRespostaIA(
  BuildContext context, {
  required String? credencial,
  required String onde,
  required String resposta,
  String pergunta = '',
}) async {
  final avisar = ScaffoldMessenger.of(context);
  if (credencial == null) {
    avisar.showSnackBar(SnackBar(content: Text(tr('Entre com o Premium ou o código de acesso para denunciar.'))));
    return;
  }
  final motivo = await showDialog<String>(context: context, builder: (_) => const _JanelaDenuncia());
  if (motivo == null) return;
  try {
    await Denuncias.enviar(credencial, onde: onde, motivo: motivo, resposta: resposta, pergunta: pergunta);
    avisar.showSnackBar(SnackBar(content: Text(tr('Denúncia enviada. Obrigado! Vamos revisar esta resposta.'))));
  } catch (e) {
    avisar.showSnackBar(SnackBar(content: Text(e is String ? e : tr('Não consegui enviar a denúncia.'))));
  }
}

class _JanelaDenuncia extends StatefulWidget {
  const _JanelaDenuncia();
  @override
  State<_JanelaDenuncia> createState() => _JanelaDenunciaState();
}

class _JanelaDenunciaState extends State<_JanelaDenuncia> {
  String? _motivo;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Denunciar resposta da IA')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(tr('O que tem de errado nesta resposta? Ela vai para a equipe do Realfy revisar.')),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final e in motivosDenuncia.entries)
              ChoiceChip(label: Text(e.value), selected: _motivo == e.key, onSelected: (_) => setState(() => _motivo = e.key)),
          ],
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancelar'))),
      FilledButton(onPressed: _motivo == null ? null : () => Navigator.pop(context, _motivo), child: Text(tr('Enviar denúncia'))),
    ],
  );
}

/// Lista das denúncias recebidas (só para o dono, com o código de acesso).
class TelaDenuncias extends StatefulWidget {
  final String credencial;
  const TelaDenuncias({super.key, required this.credencial});
  @override
  State<TelaDenuncias> createState() => _TelaDenunciasState();
}

class _TelaDenunciasState extends State<TelaDenuncias> {
  late Future<List<DenunciaRecebida>> _lista = Denuncias.listar(widget.credencial);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('Denúncias recebidas'))),
    body: RefreshIndicator(
      onRefresh: () async {
        final f = Denuncias.listar(widget.credencial);
        setState(() => _lista = f);
        await f.catchError((_) => <DenunciaRecebida>[]);
      },
      child: FutureBuilder<List<DenunciaRecebida>>(
        future: _lista,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return ListView(padding: const EdgeInsets.all(20), children: [Text('${snap.error}')]);
          final l = snap.data ?? [];
          if (l.isEmpty) return ListView(padding: const EdgeInsets.all(20), children: [Text(tr('Nenhuma denúncia até agora.'))]);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final d in l)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Cartao(
                    gap: 6,
                    children: [
                      Sobre(
                        '${fmtData(keyOf(d.quando))} · ${d.onde == 'nutricao' ? tr('Monte sua nutrição') : tr('Coach')} · ${motivosDenuncia[d.motivo] ?? d.motivo}',
                      ),
                      if (d.pergunta.isNotEmpty) Pequeno(tr('Pergunta: {0}', [d.pergunta]), muted: true),
                      Text(d.resposta),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
