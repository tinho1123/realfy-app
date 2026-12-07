import 'package:material_ui/material_ui.dart';

import '../servicos/nuvem.dart';
import '../state/diario.dart';
import '../util/datas.dart';
import '../widgets/comuns.dart';
import '../widgets/tema.dart';

/// Entra com a conta Google e faz a primeira troca com a nuvem. Devolve a mensagem para mostrar (ou null se cancelou).
Future<String?> entrarComGoogle(Diario s) async {
  final nuvem = s.nuvem;
  if (nuvem == null || !loginDisponivel) return 'O login ainda não foi ativado nesta versão do app.';
  try {
    final token = await LoginGoogle.idToken();
    if (token == null) return null;
    final (sessao, email) = await ApiNuvemHttp.entrar(token);
    final trouxe = await nuvem.conectar(sessao, email);
    if (nuvem.erro != null) return nuvem.erro;
    return trouxe > 0 ? 'Pronto! Seus dados da nuvem voltaram para este celular.' : 'Pronto! O backup automático está ligado.';
  } on ErroNuvem catch (e) {
    return e.msg;
  } catch (e) {
    return 'Não deu para entrar agora. Tente de novo.';
  }
}

/// Cartão "Conta e backup" do Perfil: entrar com Google, ver o último backup, sair e apagar a conta.
class CartaoConta extends StatefulWidget {
  final Diario s;
  const CartaoConta({super.key, required this.s});
  @override
  State<CartaoConta> createState() => _CartaoContaState();
}

class _CartaoContaState extends State<CartaoConta> {
  bool _entrando = false;

  void _aviso(String? msg) {
    if (msg != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _entrar() async {
    setState(() => _entrando = true);
    final msg = await entrarComGoogle(widget.s);
    if (!mounted) return;
    setState(() => _entrando = false);
    _aviso(msg);
  }

  Future<void> _sair() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sair da conta?'),
        content: const Text('Seus dados continuam neste celular. O backup automático para até você entrar de novo.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sair')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.s.nuvem?.sincronizar(); // sobe o que faltava antes de sair
    await widget.s.nuvem?.desconectar();
    await LoginGoogle.esquecer();
    _aviso('Você saiu da conta.');
  }

  Future<void> _apagar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar conta e dados da nuvem?'),
        content: const Text(
          'Isso apaga para sempre a sua conta do Realfy e todo o backup guardado na nuvem. '
          'Os dados deste celular continuam aqui. Não dá para desfazer.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.s.nuvem?.apagarConta();
      await LoginGoogle.esquecer();
      _aviso('Conta e dados da nuvem apagados.');
    } on ErroNuvem catch (e) {
      _aviso(e.msg);
    } catch (_) {
      _aviso('Não deu para apagar agora. Tente de novo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final nuvem = widget.s.nuvem;
    if (nuvem == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: nuvem,
      builder: (context, _) {
        final c = context.cores;
        if (!nuvem.conectado) {
          return Cartao(
            children: [
              Row(
                children: [
                  IconeQuadro(Icons.cloud_outlined, fundo: c.accentSoft),
                  const SizedBox(width: 12),
                  const Expanded(child: Titulo('Backup na nuvem', size: 17)),
                ],
              ),
              const Pequeno(
                'Entre com a sua conta Google para guardar seus registros na nuvem. Se trocar ou perder o celular, '
                'é só entrar de novo e tudo volta. As fotos de progresso continuam só no celular.',
              ),
              if (nuvem.erro != null) Nota(nuvem.erro!, aviso: true),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: !loginDisponivel || _entrando ? null : _entrar,
                  icon: _entrando ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login_rounded),
                  label: Text(_entrando ? 'Entrando…' : 'Entrar com Google'),
                ),
              ),
              if (!loginDisponivel) const Pequeno('O login ainda não foi ativado nesta versão do app.', muted: true),
            ],
          );
        }
        final ultima = nuvem.ultima;
        final status = nuvem.sincronizando
            ? 'Sincronizando…'
            : ultima == null
            ? 'Ainda não sincronizou.'
            : 'Último backup: ${pad(ultima.day)}/${pad(ultima.month)} às ${pad(ultima.hour)}:${pad(ultima.minute)}';
        return Cartao(
          children: [
            Row(
              children: [
                IconeQuadro(Icons.cloud_done_rounded, fundo: c.accentSoft, cor: c.accentDeep),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [const Titulo('Backup automático ligado', size: 17), Pequeno(nuvem.email ?? '', muted: true)],
                  ),
                ),
              ],
            ),
            Pequeno(status),
            if (nuvem.erro != null) Nota(nuvem.erro!, aviso: true),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: nuvem.sincronizando
                      ? null
                      : () async {
                          await nuvem.sincronizar();
                          _aviso(nuvem.erro ?? 'Tudo em dia com a nuvem.');
                        },
                  icon: const Icon(Icons.sync_rounded),
                  label: const Text('Sincronizar agora'),
                ),
                TextButton(onPressed: _sair, child: const Text('Sair da conta')),
              ],
            ),
            TextButton(
              onPressed: _apagar,
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              child: const Text('Apagar conta e dados da nuvem'),
            ),
          ],
        );
      },
    );
  }
}
