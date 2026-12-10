import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../data/profile_repository.dart';
import '../models/fish_definitions.dart';
import '../models/fish_models.dart';
import '../repositories/fish_repository.dart';
import 'fish_sprite.dart';

/// Clase pública conservada para los imports del Home antiguo.
/// El fondo ya es una GRANJA y solo lee la nueva colección farm_animals.
class FishbowlBackground extends StatefulWidget {
  const FishbowlBackground({
    super.key,
    required this.profileId,
    required this.repository,
    required this.profileRepository,
    required this.effectsEnabled,
  });

  final String profileId;
  final FishRepository repository;
  final ProfileRepository profileRepository;
  final bool effectsEnabled;

  @override
  State<FishbowlBackground> createState() => _FishbowlBackgroundState();
}

class _FishbowlBackgroundState extends State<FishbowlBackground> {
  // Un solo reproductor para toda la granja, no uno por cada animal.
  final AudioPlayer _player = AudioPlayer();

  @override
  void didUpdateWidget(covariant FishbowlBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) {
      unawaited(_player.stop());
    }
  }

  @override
  void dispose() {
    unawaited(_player.dispose());
    super.dispose();
  }

  Future<void> _playAnimal(FishInstance animal) async {
    final url = animal.audioUrl;
    if (url == null || url.isEmpty) return;
    try {
      await _player.stop();
      await _player.play(UrlSource(url));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('No se puede reproducir este audio: $e')),
      );
    }
  }

  void _openAnimal(FishInstance animal) {
    unawaited(_playAnimal(animal)); // suena al pulsar, sin bloquear la ficha.
    final definition = getFishDefinitionById(animal.fishId);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: const Color(0xFF243625),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: 186, child: FishSprite(
              fish: animal, showEffects: widget.effectsEnabled,
            )),
            const SizedBox(height: 10),
            Text(definition.name, textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('${_rarityName(definition.rarity)} · ${_modsName(animal)}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            if (animal.senderProfileId case final String senderId when senderId.isNotEmpty)
              FutureBuilder(
                future: widget.profileRepository.getProfileById(senderId),
                builder: (context, snap) => Text(
                  'Enviado por: ${snap.data?.name ?? senderId}',
                  style: const TextStyle(color: Color(0xFFF5D48D), fontWeight: FontWeight.bold),
                ),
              )
            else
              const Text('Añadido por ti', style: TextStyle(color: Colors.white70)),
            if (animal.audioUrl?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _playAnimal(animal),
                icon: const Icon(Icons.volume_up),
                label: const Text('Volver a escuchar'),
              ),
            ],
            const SizedBox(height: 12),
            TextButton(onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cerrar', style: TextStyle(color: Colors.white))),
          ]),
        ),
      ),
    ).then((_) {
      if (mounted) unawaited(_player.stop());
    });
  }

  String _rarityName(FishRarity rarity) {
    switch (rarity) {
      case FishRarity.comun: return 'Común';
      case FishRarity.pocoComun: return 'Poco común';
      case FishRarity.epico: return 'Épico';
      case FishRarity.legendario: return 'Legendario';
    }
  }

  String _modsName(FishInstance animal) {
    final tags = <String>[
      if (animal.shiny) 'Shiny',
      ...animal.modifiers.map((mod) {
        switch (mod) {
          case 'fuego': return 'Fuego';
          case 'hielo': return 'Hielo';
          case 'arcoiris': return 'Arcoíris';
          case 'electrico': return 'Eléctrico';
          case 'toxico': return 'Tóxico';
          case 'fantasma': return 'Fantasma';
          default: return mod;
        }
      }),
    ];
    return tags.isEmpty ? 'Normal' : tags.join(' · ');
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<FishInstance>>(
        stream: widget.repository.watchFarm(widget.profileId),
        builder: (context, snap) {
          final animals = snap.data ?? const <FishInstance>[];
          return LayoutBuilder(builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;
            return Stack(fit: StackFit.expand, children: [
              const RepaintBoundary(child: CustomPaint(painter: _FarmPainter())),
              // Mantener un límite de widgets animados evita bloquear el Home.
              for (final animal in animals.take(100))
                GrazingAnimal(
                  key: ValueKey(animal.id),
                  fish: animal,
                  areaWidth: w,
                  areaHeight: h,
                  effectsEnabled: widget.effectsEnabled,
                  onTap: () => _openAnimal(animal),
                ),
            ]);
          });
        },
      );
}

/// Animales que pasean distancias cortas por el suelo; nunca nadan ni vuelan
/// por toda la pantalla como ocurría con SwimmingFish.
class GrazingAnimal extends StatefulWidget {
  const GrazingAnimal({
    super.key,
    required this.fish,
    required this.areaWidth,
    required this.areaHeight,
    required this.effectsEnabled,
    required this.onTap,
  });

  final FishInstance fish;
  final double areaWidth;
  final double areaHeight;
  final bool effectsEnabled;
  final VoidCallback onTap;

  @override
  State<GrazingAnimal> createState() => _GrazingAnimalState();
}

class _GrazingAnimalState extends State<GrazingAnimal> {
  late final Random _random;
  Timer? _stepTimer;
  late double _left;
  late double _top;
  late double _size;
  bool _flip = false;
  Duration _duration = const Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    _random = Random(widget.fish.id.hashCode);
    _size = 58 + _random.nextDouble() * 38;
    _left = _random.nextDouble() * _maxX;
    _top = _minY + _random.nextDouble() * max(1, _maxY - _minY);
    _scheduleWalk();
  }

  double get _maxX => max(0, widget.areaWidth - _size);
  double get _minY => min(max(0, widget.areaHeight - _size), widget.areaHeight * 0.53);
  double get _maxY => max(_minY, widget.areaHeight - _size - 8);

  void _scheduleWalk() {
    _stepTimer?.cancel();
    _stepTimer = Timer(Duration(milliseconds: 2900 + _random.nextInt(3900)), () {
      if (!mounted) return;
      final nextX = (_left + (_random.nextDouble() - 0.5) * 160)
          .clamp(0.0, _maxX).toDouble();
      final nextY = (_top + (_random.nextDouble() - 0.5) * 30)
          .clamp(_minY, _maxY).toDouble();
      setState(() {
        _flip = nextX < _left;
        _left = nextX;
        _top = nextY;
        _duration = Duration(milliseconds: 2000 + _random.nextInt(2700));
      });
      _scheduleWalk();
    });
  }

  @override
  void didUpdateWidget(covariant GrazingAnimal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.areaWidth != widget.areaWidth ||
        oldWidget.areaHeight != widget.areaHeight) {
      _left = _left.clamp(0.0, _maxX).toDouble();
      _top = _top.clamp(_minY, _maxY).toDouble();
    }
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedPositioned(
        duration: _duration,
        curve: Curves.easeInOutSine,
        left: _left,
        top: _top,
        width: _size,
        height: _size,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Stack(clipBehavior: Clip.none, children: [
            Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..scale(_flip ? -1.0 : 1.0, 1.0),
              child: FishSprite(fish: widget.fish, showEffects: widget.effectsEnabled),
            ),
            if (widget.fish.audioUrl?.isNotEmpty == true)
              const Positioned(
                right: 0, top: -3,
                child: Icon(Icons.volume_up_rounded, color: Color(0xFFFFE3A0), size: 19),
              ),
          ]),
        ),
      );
}

class _FarmPainter extends CustomPainter {
  const _FarmPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final sky = Paint()..shader = const LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Color(0xFF7DBFE1), Color(0xFFC7E8DF)],
    ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    // Colinas y pastos con líneas orgánicas, sin imágenes externas.
    final hills = Path()
      ..moveTo(0, h * .47)
      ..quadraticBezierTo(w * .26, h * .35, w * .54, h * .49)
      ..quadraticBezierTo(w * .82, h * .38, w, h * .45)
      ..lineTo(w, h)..lineTo(0, h)..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF6EAD65));
    final field = Path()
      ..moveTo(0, h * .61)
      ..quadraticBezierTo(w * .36, h * .52, w, h * .62)
      ..lineTo(w, h)..lineTo(0, h)..close();
    canvas.drawPath(field, Paint()..color = const Color(0xFF448A4D));

    final random = Random(2401);
    for (var i = 0; i < 115; i++) {
      final x = random.nextDouble() * w;
      final y = h * .60 + random.nextDouble() * h * .40;
      canvas.drawLine(Offset(x, y), Offset(x + 2, y - 5),
        Paint()..color = (i % 4 == 0 ? const Color(0xFFFFDB89) : const Color(0xFF74B964))
          ..strokeWidth = 1.2);
    }

    // Granja y tejado: desplazado arriba para dejar el pasto libre.
     final barnX = w * .58;
    final barnW = w * .31;
    final barnH = min(h * .27, 160.0);
    final barnY = h * .60 - barnH * .98;
    final wood = Paint()..color = const Color(0xFFB84B38);
    final roof = Paint()..color = const Color(0xFF70402D);
    canvas.drawRect(Rect.fromLTWH(barnX, barnY + barnH * .30, barnW, barnH * .68), wood);
    canvas.drawPath(Path()
      ..moveTo(barnX - 12, barnY + barnH * .33)
      ..lineTo(barnX + barnW * .5, barnY - barnH * .06)
      ..lineTo(barnX + barnW + 12, barnY + barnH * .33)
      ..close(), roof);
    final door = Rect.fromLTWH(barnX + barnW * .32, barnY + barnH * .58,
      barnW * .36, barnH * .40);
    canvas.drawRect(door, Paint()..color = const Color(0xFF593D2B));
    final trim = Paint()..color = const Color(0xFFF3D3A1)..strokeWidth = 3..style = PaintingStyle.stroke;
    canvas.drawRect(door, trim);
    canvas.drawLine(door.topLeft, door.bottomRight, trim);
    canvas.drawLine(door.topRight, door.bottomLeft, trim);
    canvas.drawCircle(Offset(barnX + barnW * .50, barnY + barnH * .26),
      barnW * .065, Paint()..color = const Color(0xFF583728));

    // Valla horizontal (al fondo, detrás de los animales).
    final fence = Paint()..color = const Color(0xFF9D7547)..strokeWidth = 7..strokeCap = StrokeCap.round;
    final fenceY = h * .54;
    canvas.drawLine(Offset(0, fenceY), Offset(w, fenceY), fence);
    canvas.drawLine(Offset(0, fenceY + 16), Offset(w, fenceY + 16), fence);
    for (var x = 8.0; x < w; x += 48) {
      canvas.drawLine(Offset(x, fenceY - 13), Offset(x, fenceY + 26),
        Paint()..color = const Color(0xFFAD8253)..strokeWidth = 9..strokeCap = StrokeCap.round);
    }

    // Montones de heno, decoración estática del terreno.
    final hayPaint = Paint()..color = const Color(0xFFE2B65E);
    final y = h * .83;
    for (var i = 0; i < 3; i++) {
      final x = w * .07 + i * 24;
      canvas.drawRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y + (i % 2) * 11, 34, 28),
        const Radius.circular(6)), hayPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FarmPainter oldDelegate) => false;
}
