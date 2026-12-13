import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../widgets/comuns.dart';
import '../l10n/tr.dart';

/// Lê o código de barras de um produto com a câmera (ou deixa digitar). Devolve os números.
class TelaScanner extends StatefulWidget {
  const TelaScanner({super.key});
  @override
  State<TelaScanner> createState() => _TelaScannerState();
}

class _TelaScannerState extends State<TelaScanner> {
  final _ctl = MobileScannerController(formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE]);
  bool _lido = false;

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _devolver(String? codigo) {
    final c = (codigo ?? '').replaceAll(RegExp(r'\D'), '');
    if (_lido || c.length < 8) return;
    _lido = true;
    Navigator.pop(context, c);
  }

  Future<void> _digitar() async {
    final t = TextEditingController();
    final c = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Digitar o código')),
        content: TextField(
          controller: t,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(hintText: tr('Números embaixo das barras')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancelar'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, t.text), child: Text(tr('Buscar'))),
        ],
      ),
    );
    _devolver(c);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(tr('Código de barras'), style: TextStyle(fontWeight: FontWeight.w800)),
    ),
    body: Column(
      children: [
        Expanded(
          child: MobileScanner(
            controller: _ctl,
            onDetect: (cap) => _devolver(cap.barcodes.firstOrNull?.rawValue),
            errorBuilder: (context, erro) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  erro.errorCode == MobileScannerErrorCode.permissionDenied
                      ? tr('Sem permissão para usar a câmera. Libere nas configurações do celular ou digite o código.')
                      : tr('Não consegui abrir a câmera. Digite o código.'),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              spacing: 10,
              children: [
                Pequeno(
                  tr('Aponte para o código de barras da embalagem. Os dados vêm do Open Food Facts (gratuito, precisa de internet).'),
                  muted: true,
                ),
                OutlinedButton.icon(onPressed: _digitar, icon: const Icon(Icons.keyboard_rounded), label: Text(tr('Digitar o código'))),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
