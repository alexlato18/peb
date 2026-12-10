import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Reproductor interno de los vídeos publicados en el muro de PEB.
/// No envía la URL a Chrome ni a ningún gestor de descargas.
class SocialVideoPlayerScreen extends StatefulWidget {
  const SocialVideoPlayerScreen({
    super.key,
    required this.videoUrl,
  });

  final String videoUrl;

  @override
  State<SocialVideoPlayerScreen> createState() =>
      _SocialVideoPlayerScreenState();
}

class _SocialVideoPlayerScreenState extends State<SocialVideoPlayerScreen> {
  VideoPlayerController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    VideoPlayerController? pending;
    try {
      final uri = Uri.tryParse(widget.videoUrl);
      if (uri == null || !uri.hasScheme ||
          !(uri.scheme == 'https' || uri.scheme == 'http')) {
        throw const FormatException('URL de vídeo no válida');
      }

      final controller = VideoPlayerController.networkUrl(uri);
      pending = controller;
      await controller.initialize();
      await controller.setLooping(false);

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _loading = false;
        _error = null;
      });
      // Al entrar al reproductor se inicia el vídeo directamente.
      await controller.play();
    } catch (error) {
      // Si falla la inicialización, liberamos cualquier controlador parcial.
      if (!identical(_controller, pending)) {
        await pending?.dispose();
      }
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      final duration = controller.value.duration;
      if (duration > Duration.zero && controller.value.position >= duration) {
        await controller.seekTo(Duration.zero);
      }
      await controller.play();
    }
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Vídeo del muro'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null || _controller == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, color: Colors.white70, size: 44),
                          const SizedBox(height: 12),
                          const Text(
                            'No se pudo reproducir el vídeo.',
                            style: TextStyle(color: Colors.white),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _error ?? '',
                            style: const TextStyle(color: Colors.white54, fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: _controller!,
                    builder: (context, video, _) {
                      final controller = _controller!;
                      final durationMs = video.duration.inMilliseconds;
                      final safeDurationMs = durationMs > 0 ? durationMs : 1;
                      final positionMs = video.position.inMilliseconds
                          .clamp(0, safeDurationMs)
                          .toDouble();

                      return Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: AspectRatio(
                                aspectRatio: video.aspectRatio > 0
                                    ? video.aspectRatio
                                    : 16 / 9,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    VideoPlayer(controller),
                                    if (video.isBuffering)
                                      const Center(child: CircularProgressIndicator()),
                                    if (video.hasError)
                                      Center(
                                        child: Text(
                                          video.errorDescription ?? 'Error de reproducción',
                                          style: const TextStyle(color: Colors.white),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                            child: Row(
                              children: [
                                IconButton(
                                  tooltip: video.isPlaying ? 'Pausar' : 'Reproducir',
                                  onPressed: _togglePlayback,
                                  color: Colors.white,
                                  iconSize: 32,
                                  icon: Icon(
                                    video.isPlaying
                                        ? Icons.pause_circle_filled
                                        : Icons.play_circle_fill,
                                  ),
                                ),
                                Expanded(
                                  child: Slider(
                                    min: 0,
                                    max: safeDurationMs.toDouble(),
                                    value: positionMs,
                                    onChanged: durationMs <= 0
                                        ? null
                                        : (millis) => controller.seekTo(
                                              Duration(milliseconds: millis.round()),
                                            ),
                                  ),
                                ),
                                Text(
                                  '${_formatDuration(video.position)} / '
                                  '${_formatDuration(video.duration)}',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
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
}
