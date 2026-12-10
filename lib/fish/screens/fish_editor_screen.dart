import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import '../models/fish_models.dart';
import '../widgets/fish_sprite.dart';

/// Editor de animal: fotos, pintura, texto y un audio de hasta 20 s.
/// Se envían las URL al repositorio una vez terminadas ambas subidas.
class FishEditorScreen extends StatefulWidget {
  const FishEditorScreen({
    super.key,
    required this.fish,
    required this.profileId,
  });

  final FishInstance fish;
  final String profileId;

  @override
  State<FishEditorScreen> createState() => _FishEditorScreenState();
}

class _FishEditorScreenState extends State<FishEditorScreen> {
  static const int maxAudioSeconds = 20;
  static const int maxAudioBytes = 4 * 1024 * 1024;
  static const double canvasSize = 320;

  final GlobalKey _captureKey = GlobalKey();
  final List<_PaintStroke> _strokes = [];
  final List<_TextSticker> _texts = [];
  final List<_ImageSticker> _images = [];
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _preview = AudioPlayer();

  Color _paintColor = Colors.white;
  double _strokeWidth = 5;
  bool _saving = false;
  bool _exporting = false;
  bool _recording = false;
  String? _recordPath;
  int _recordSeconds = 0;
  Timer? _recordTimer;

  @override
  void dispose() {
    _recordTimer?.cancel();
    unawaited(_recorder.dispose());
    unawaited(_preview.dispose());
    // Tras salir del editor la subida ya ha terminado (o se ha cancelado).
    if (_recordPath != null) {
      unawaited(File(_recordPath!).delete().then<void>((_) {}, onError: (Object _, StackTrace __) {}));
    }
    super.dispose();
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$error')),
    );
  }

  Future<void> _startRecording() async {
    if (_saving || _recording) return;
    try {
      if (!await _recorder.hasPermission()) {
        _showError('Permite el acceso al micrófono para grabar al animal.');
        return;
      }
      await _preview.stop();
      final previous = _recordPath;
      if (previous != null && await File(previous).exists()) {
        await File(previous).delete();
      }
      final path = '${Directory.systemTemp.path}/peb_animal_${DateTime.now().microsecondsSinceEpoch}.m4a';
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: path,
      );
      if (!mounted) return;
      setState(() {
        _recording = true;
        _recordPath = null;
        _recordSeconds = 0;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || !_recording) {
          timer.cancel();
          return;
        }
        setState(() => _recordSeconds++);
        if (_recordSeconds >= maxAudioSeconds) {
          timer.cancel();
          unawaited(_stopRecording());
        }
      });
    } catch (e) {
      _showError('No se ha podido iniciar la grabación: $e');
    }
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    if (!_recording) return;
    try {
      final path = await _recorder.stop();
      if (!mounted) return;
      if (path == null || !await File(path).exists()) {
        throw StateError('La grabación no ha generado un archivo.');
      }
      if (await File(path).length() > maxAudioBytes) {
        await File(path).delete();
        throw StateError('El audio supera el límite de 4 MB.');
      }
      setState(() {
        _recording = false;
        _recordPath = path;
      });
    } catch (e) {
      if (mounted) setState(() => _recording = false);
      _showError('Error al finalizar el audio: $e');
    }
  }

  Future<void> _playPreview() async {
    if (_recordPath == null) return;
    try {
      await _preview.stop();
      await _preview.play(DeviceFileSource(_recordPath!));
    } catch (e) {
      _showError('No se ha podido reproducir la grabación: $e');
    }
  }

  Future<void> _removeAudio() async {
    await _preview.stop();
    if (_recording) {
      await _recorder.cancel();
      _recordTimer?.cancel();
    }
    if (_recordPath != null) {
      final local = File(_recordPath!);
      if (await local.exists()) await local.delete();
    }
    if (!mounted) return;
    setState(() {
      _recording = false;
      _recordPath = null;
      _recordSeconds = 0;
    });
  }

  Future<void> _addText() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Añadir texto'),
        content: TextField(
          controller: controller,
          maxLength: 45,
          decoration: const InputDecoration(hintText: '¿Qué quieres ponerle?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Añadir')),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || value == null || value.isEmpty) return;
    setState(() => _texts.add(
          _TextSticker(value, const Offset(92, 108), _paintColor),
        ));
  }

  Future<void> _addImage() async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;
      setState(() => _images.add(
            _ImageSticker(File(picked.path), const Offset(95, 95), 115),
          ));
    } catch (e) {
      _showError('No se ha podido añadir la foto: $e');
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _exporting = true;
    });
    Reference? imageRef;
    Reference? audioRef;
    try {
      if (_recording) await _stopRecording();
      // Ocultar controles antes de capturar el lienzo.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
      final boundary = _captureKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('No se ha podido capturar el editor.');
      final img = await boundary.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) throw StateError('No se ha podido convertir la imagen.');
      final png = data.buffer.asUint8List();
      final stamp = DateTime.now().microsecondsSinceEpoch;

      imageRef = FirebaseStorage.instance.ref(
        'farm_custom/${widget.profileId}/${widget.fish.id}_$stamp.png',
      );
      await imageRef.putData(png, SettableMetadata(contentType: 'image/png'));
      final imageUrl = await imageRef.getDownloadURL();

      String? audioUrl;
      String? audioStoragePath;
      if (_recordPath != null) {
        audioRef = FirebaseStorage.instance.ref(
          'farm_audio/${widget.profileId}/${widget.fish.id}_$stamp.m4a',
        );
        await audioRef.putFile(
          File(_recordPath!),
          SettableMetadata(contentType: 'audio/mp4'),
        );
        audioUrl = await audioRef.getDownloadURL();
        audioStoragePath = audioRef.fullPath;
      }

      if (!mounted) return;
      Navigator.pop(
        context,
        widget.fish.copyWith(
          customImageUrl: imageUrl,
          audioUrl: audioUrl,
          audioStoragePath: audioStoragePath,
          audioDurationSeconds: audioUrl == null ? null : _recordSeconds,
        ),
      );
    } catch (e) {
      // Un archivo sin confirmar no debe quedar abandonado en Storage.
      if (audioRef != null) {
        try { await audioRef.delete(); } catch (_) {}
      }
      if (imageRef != null) {
        try { await imageRef.delete(); } catch (_) {}
      }
      _showError('No se ha podido guardar el animal: $e');
    } finally {
      if (mounted) setState(() {
        _saving = false;
        _exporting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const surface = Color(0xFF233829);
    return Scaffold(
      backgroundColor: const Color(0xFF15281A),
      appBar: AppBar(
        backgroundColor: surface,
        foregroundColor: Colors.white,
        title: const Text('Personalizar animal'),
        actions: [
          IconButton(
            tooltip: 'Guardar animal',
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.check_circle_outline),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text('Dibuja, pega fotos, escribe... y ponle voz.',
                style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 14),
            Center(
              child: RepaintBoundary(
                key: _captureKey,
                child: Container(
                  width: canvasSize,
                  height: canvasSize,
                  color: Colors.transparent,
                  child: Stack(
                    children: [
                      Center(
                        child: SizedBox(
                          width: 238, height: 238,
                          child: FishSprite(fish: widget.fish, showEffects: false),
                        ),
                      ),
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onPanStart: (d) => setState(() => _strokes.add(
                                _PaintStroke(_paintColor, _strokeWidth, [d.localPosition]),
                              )),
                          onPanUpdate: (d) => setState(() {
                            if (_strokes.isNotEmpty) {
                              _strokes.last.points.add(d.localPosition);
                            }
                          }),
                          child: CustomPaint(painter: _DrawingPainter(_strokes)),
                        ),
                      ),
                      for (final image in _images)
                        Positioned(
                          left: image.position.dx, top: image.position.dy,
                          child: GestureDetector(
                            onPanUpdate: (d) => setState(() => image.position += d.delta),
                            child: Stack(clipBehavior: Clip.none, children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(image.file,
                                  width: image.size, height: image.size, fit: BoxFit.cover),
                              ),
                              if (!_exporting)
                                Positioned(
                                  right: -10, bottom: -10,
                                  child: GestureDetector(
                                    onPanUpdate: (d) => setState(() {
                                      image.size = (image.size + d.delta.dx).clamp(50.0, 260.0).toDouble();
                                    }),
                                    child: const CircleAvatar(
                                      radius: 14, backgroundColor: Colors.white,
                                      child: Icon(Icons.open_in_full, size: 15, color: Colors.black),
                                    ),
                                  ),
                                ),
                            ]),
                          ),
                        ),
                      for (final text in _texts)
                        Positioned(
                          left: text.position.dx, top: text.position.dy,
                          child: GestureDetector(
                            onPanUpdate: (d) => setState(() => text.position += d.delta),
                            child: Text(text.value,
                              style: TextStyle(
                                color: text.color, fontSize: 26, fontWeight: FontWeight.bold,
                                shadows: const [Shadow(color: Colors.black, blurRadius: 5)],
                              )),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              ElevatedButton.icon(onPressed: _saving ? null : _addText,
                icon: const Icon(Icons.text_fields), label: const Text('Texto')),
              ElevatedButton.icon(onPressed: _saving ? null : _addImage,
                icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('Foto')),
              ElevatedButton.icon(
                onPressed: _saving ? null : () => setState(() => _strokes.clear()),
                icon: const Icon(Icons.delete_outline), label: const Text('Borrar dibujo')),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
              for (final c in [Colors.white, Colors.redAccent, Colors.amberAccent,
                Colors.lightGreenAccent, Colors.cyanAccent, Colors.purpleAccent, Colors.black])
                GestureDetector(
                  onTap: () => setState(() => _paintColor = c),
                  child: Container(width: 30, height: 30,
                    decoration: BoxDecoration(
                      color: c, shape: BoxShape.circle,
                      border: Border.all(color: c == _paintColor ? Colors.orange : Colors.grey,
                        width: c == _paintColor ? 4 : 1),
                    )),
                ),
            ]),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('Pincel', style: TextStyle(color: Colors.white70)),
              SizedBox(width: 220, child: Slider(
                value: _strokeWidth, min: 2, max: 18,
                onChanged: (v) => setState(() => _strokeWidth = v),
              )),
            ]),
            Card(
              color: surface,
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(children: [
                  const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.mic, color: Colors.orangeAccent),
                    SizedBox(width: 8),
                    Text('Voz del animal', style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                  ]),
                  const SizedBox(height: 4),
                  Text(_recording
                      ? 'Grabando... $_recordSeconds / $maxAudioSeconds s'
                      : _recordPath != null
                          ? 'Audio grabado: $_recordSeconds s'
                          : 'Opcional · máximo $maxAudioSeconds segundos',
                    style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                    FilledButton.icon(
                      onPressed: _saving ? null : (_recording ? _stopRecording : _startRecording),
                      icon: Icon(_recording ? Icons.stop_circle : Icons.fiber_manual_record),
                      label: Text(_recording ? 'Parar' : 'Grabar'),
                    ),
                    if (_recordPath != null && !_recording) ...[
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _playPreview,
                        icon: const Icon(Icons.play_arrow), label: const Text('Escuchar')),
                      IconButton(
                        tooltip: 'Descartar audio',
                        onPressed: _saving ? null : _removeAudio,
                        icon: const Icon(Icons.delete, color: Colors.redAccent),
                      ),
                    ],
                  ]),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaintStroke {
  _PaintStroke(this.color, this.width, this.points);
  final Color color;
  final double width;
  final List<Offset> points;
}

class _DrawingPainter extends CustomPainter {
  const _DrawingPainter(this.strokes);
  final List<_PaintStroke> strokes;
  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = stroke.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (stroke.points.length == 1) {
        canvas.drawCircle(stroke.points.first, stroke.width / 2, paint);
      } else {
        for (var i = 0; i < stroke.points.length - 1; i++) {
          canvas.drawLine(stroke.points[i], stroke.points[i + 1], paint);
        }
      }
    }
  }
  @override
  bool shouldRepaint(covariant _DrawingPainter oldDelegate) => true;
}

class _TextSticker {
  _TextSticker(this.value, this.position, this.color);
  final String value;
  Offset position;
  final Color color;
}

class _ImageSticker {
  _ImageSticker(this.file, this.position, this.size);
  final File file;
  Offset position;
  double size;
}
