import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../state/diario.dart';
import 'comuns.dart';
import 'tema.dart';

/// Vídeo do exercício pelo player oficial do YouTube. A pessoa escolhe um vídeo
/// (de preferência animado) e cola o link; o app guarda e passa a tocar aqui.
/// O vídeo continua sendo do canal: nada é baixado ou copiado para o app.
class CartaoVideo extends StatelessWidget {
  final Diario s;
  final String varianteId, nome;

  /// Vídeo escolhido pelo app para este exercício, usado quando a pessoa não escolheu outro.
  final String? padrao;
  const CartaoVideo({super.key, required this.s, required this.varianteId, required this.nome, this.padrao});

  /// Guardado como "id" ou "id|s" (Short, vídeo vertical).
  static (String, bool)? ler(String? v) {
    if (v == null || v.isEmpty) return null;
    final p = v.split('|');
    return (p[0], p.length > 1 && p[1] == 's');
  }

  /// Extrai o vídeo de um link do YouTube (normal, youtu.be ou Shorts).
  static String? deLink(String link) {
    final t = link.trim();
    final id = YoutubePlayerController.convertUrlToId(t);
    if (id == null) return null;
    return t.contains('/shorts/') ? '$id|s' : id;
  }

  Future<void> _procurar() => launchUrl(
    Uri.parse('https://www.youtube.com/results?search_query=${Uri.encodeQueryComponent('$nome animação 3D')}'),
    mode: LaunchMode.externalApplication,
  );

  Future<void> _colar(BuildContext context) async {
    final clip = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    if (!context.mounted) return;
    final ctrl = TextEditingController(text: deLink(clip) != null ? clip.trim() : '');
    final valor = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Link do vídeo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('No YouTube, toque em Compartilhar > Copiar link e cole aqui.'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'https://youtube.com/shorts/...'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Salvar')),
        ],
      ),
    );
    ctrl.dispose();
    if (valor == null || !context.mounted) return;
    final v = deLink(valor);
    if (v == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Esse link não parece ser de um vídeo do YouTube.')));
      return;
    }
    s.setVideo(varianteId, v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cores, escolhido = s.videos[varianteId], atual = ler(escolhido ?? padrao);
    return Cartao(
      gap: 10,
      children: [
        Row(
          children: [
            Icon(Icons.play_circle_outline_rounded, size: 20, color: c.accentDeep),
            const SizedBox(width: 8),
            const Expanded(child: Titulo('Vídeo do exercício', size: 16)),
            if (atual != null)
              PopupMenuButton<int>(
                icon: Icon(Icons.more_vert_rounded, color: c.muted),
                onSelected: (i) => i == 0 ? _colar(context) : s.setVideo(varianteId, null),
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 0, child: Text('Trocar vídeo')),
                  if (escolhido != null) PopupMenuItem(value: 1, child: Text(padrao != null ? 'Voltar ao vídeo do app' : 'Remover vídeo')),
                ],
              ),
          ],
        ),
        if (atual != null)
          _Player(key: ValueKey(atual.$1), id: atual.$1, vertical: atual.$2)
        else ...[
          const Pequeno(
            'Escolha um vídeo no YouTube, de preferência animado, que mostre bem o movimento. Copie o link e cole aqui: ele fica salvo e passa a tocar nesta tela.',
            muted: true,
          ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(onPressed: _procurar, icon: const Icon(Icons.search_rounded, size: 18), label: const Text('Procurar')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _colar(context),
                  icon: const Icon(Icons.content_paste_rounded, size: 18),
                  label: const Text('Colar link'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Player extends StatefulWidget {
  final String id;
  final bool vertical;
  const _Player({super.key, required this.id, required this.vertical});
  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  late final YoutubePlayerController _ctrl = YoutubePlayerController.fromVideoId(
    videoId: widget.id,
    autoPlay: true,
    // Sem controles, legendas nem anotações, e sem toque no vídeo: só a animação rodando.
    params: const YoutubePlayerParams(
      mute: true,
      showControls: false,
      showVideoAnnotations: false,
      enableCaption: false,
      pointerEvents: PointerEvents.none,
      strictRelatedVideos: true,
    ),
  );
  StreamSubscription<YoutubePlayerValue>? _sub;
  StreamSubscription<YoutubeVideoState>? _pos;
  Duration? _duracao;

  @override
  void initState() {
    super.initState();
    // O "loop" do YouTube não repete um vídeo sozinho (só playlists): volta ao início quando acaba.
    _sub = _ctrl.listen((v) {
      if (v.playerState == PlayerState.playing && _duracao == null) {
        _ctrl.duration.then((d) => _duracao = Duration(milliseconds: (d * 1000).round()));
      }
      if (v.playerState == PlayerState.ended || v.playerState == PlayerState.paused) {
        _voltarAoInicio();
      }
    });
    // Volta ao início um pouco antes do fim, para o YouTube não mostrar a tela final com outros vídeos.
    _pos = _ctrl.videoStateStream.listen((e) {
      final d = _duracao;
      if (d != null && d > const Duration(seconds: 1) && e.position >= d - const Duration(milliseconds: 400)) {
        _voltarAoInicio();
      }
    });
  }

  void _voltarAoInicio() {
    _ctrl.seekTo(seconds: 0, allowSeekAhead: true);
    _ctrl.playVideo();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _pos?.cancel();
    _ctrl.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: YoutubePlayer(controller: _ctrl, aspectRatio: widget.vertical ? 9 / 16 : 16 / 9),
    );
    // Short em pé: limita a altura para não ocupar a tela toda.
    return widget.vertical
        ? Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 420), child: player),
          )
        : player;
  }
}
