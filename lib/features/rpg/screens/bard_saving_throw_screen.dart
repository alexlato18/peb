import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../models/rpg_character_model.dart';

/// Tirada presencial: no registra el resultado ni modifica hechizos.
class BardSavingThrowScreen extends StatefulWidget {
  const BardSavingThrowScreen({super.key, required this.character});
  final RpgCharacterModel character;

  @override
  State<BardSavingThrowScreen> createState() => _BardSavingThrowScreenState();
}

class _BardSavingThrowScreenState extends State<BardSavingThrowScreen>
    with TickerProviderStateMixin {
  late final AnimationController _throw;
  late final AnimationController _reveal;
  final math.Random _random = math.Random.secure();
  bool _rolling = false;
  int? _result;
  int? _pendingResult;

  @override
  void initState() {
    super.initState();
    _throw = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2150),
    );
    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
  }

  @override
  void dispose() {
    _throw.dispose();
    _reveal.dispose();
    super.dispose();
  }

  Future<void> _roll() async {
    if (_rolling) return;
    final rolled = _random.nextInt(20) + 1;
    setState(() {
      _result = null;
      _pendingResult = rolled;
      _rolling = true;
    });
    _reveal.reset();
    try {
      await _throw.forward(from: 0);
      if (!mounted) return;
      setState(() {
        _result = rolled;
        _rolling = false;
      });
      _reveal.forward(from: 0);
    } catch (_) {
      // Una pantalla cerrada durante la animación no debe publicar resultados.
    }
  }

  int _displayFace(double t) {
    if (!_rolling) return _result ?? 0;
    if (t >= .88) return _pendingResult ?? 0;
    // Vista previa rápida; el valor definitivo se calcula una sola vez.
    return 1 + ((t * 163).floor() % 20);
  }

  @override
  Widget build(BuildContext context) {
    final dc = widget.character.bardSaveDc;
    final success = _result != null && _result! >= dc;
    final chance = (21 - dc) * 5;

    return Scaffold(
      backgroundColor: const Color(0xFF0F1A22),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1A22),
        foregroundColor: const Color(0xFFF9E6C7),
        title: const Text('Salvación del Bardo'),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        children: [
          const Text('RESISTENCIA ARCANA',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFFEAC98D),
                fontWeight: FontWeight.w900, letterSpacing: 3, fontSize: 13)),
          const SizedBox(height: 8),
          Text('Bardo · Nivel ${widget.character.level}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white,
                fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          const Text('Cuando alguien te aplique una carta de hechizo IRL, '
              'puedes tirar el d20. Si igualas o superas la dificultad, '
              'el hechizo no tiene efecto sobre ti.',
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.5, color: Color(0xFFC9CFD9))),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: _InfoTile(label: 'DIFICULTAD', value: '$dc+',
                icon: Icons.shield_outlined)),
              const SizedBox(width: 10),
              Expanded(child: _InfoTile(label: 'ÉXITO', value: '$chance%',
                icon: Icons.auto_awesome)),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 290,
            child: AnimatedBuilder(
              animation: Listenable.merge([_throw, _reveal]),
              builder: (context, child) {
                final t = _throw.value;
                final landing = Curves.easeOutCubic.transform(t);
                final spin = _rolling
                    ? (1 - landing) * math.pi * 8
                    : 0.0;
                final jump = _rolling
                    ? math.sin(t * math.pi * 3).abs() * (1 - t) * 22
                    : 0.0;
                final zoom = _rolling
                    ? 1 + .11 * math.sin(t * math.pi * 5) * (1 - t)
                    : 1 + .05 * math.sin(_reveal.value * math.pi);

                return Center(child: Transform.translate(
                  offset: Offset(0, -jump),
                  child: Transform.scale(
                    scale: zoom,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0015)
                        ..rotateY(spin)
                        ..rotateZ(spin * .4),
                      child: CustomPaint(
                        size: const Size(260, 260),
                        painter: _D20Painter(
                          face: _displayFace(t),
                          reveal: _reveal.value,
                          success: success,
                        ),
                      ),
                    ),
                  ),
                ));
              },
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: a, child: child),
            ),
            child: _result == null
                ? Padding(
                    key: const ValueKey('tip'),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(_rolling ? 'LOS DADOS DECIDEN...' : 'LISTO PARA TIRAR',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Color(0xFFE5D0A9),
                        letterSpacing: 2, fontWeight: FontWeight.w800)),
                  )
                : Container(
                    key: ValueKey(_result),
                    margin: const EdgeInsets.symmetric(vertical: 9),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: success ? const Color(0xFF153F35) : const Color(0xFF482526),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: success
                          ? const Color(0xFF62DDB7) : const Color(0xFFFF8C80)),
                    ),
                    child: Column(children: [
                      Text(success ? '¡SALVACIÓN SUPERADA!' : 'SALVACIÓN FALLIDA',
                        style: TextStyle(fontWeight: FontWeight.w900,
                            color: success ? const Color(0xFF99F0CD)
                                : const Color(0xFFFFAF9D),
                            letterSpacing: 1.4)),
                      const SizedBox(height: 5),
                      Text(success
                          ? '$_result ≥ $dc · El hechizo IRL queda anulado.'
                          : '$_result < $dc · El hechizo IRL se aplica.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white)),
                    ]),
                  ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _rolling ? null : _roll,
            icon: const Icon(Icons.casino),
            label: Text(_rolling ? 'TIRANDO EL DADO...' : 'TIRAR D20'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE4BF77),
              foregroundColor: const Color(0xFF1E222D),
              minimumSize: const Size.fromHeight(56),
              textStyle: const TextStyle(fontWeight: FontWeight.w900,
                  letterSpacing: 1),
            ),
          ),
          const SizedBox(height: 18),
          const Text('La aplicación no guarda resultados ni aplica efectos '
              'por su cuenta. Se utiliza cuando corresponda en la vida real.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, height: 1.5, fontSize: 12)),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
    decoration: BoxDecoration(
      color: const Color(0xFF1D2D35),
      border: Border.all(color: const Color(0xFF4E6670)),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(children: [
      Icon(icon, size: 23, color: const Color(0xFFEAC98D)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white60,
              fontWeight: FontWeight.w700, fontSize: 10, letterSpacing: 1.3)),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontSize: 22,
              fontWeight: FontWeight.w900, color: Colors.white)),
        ],
      )),
    ]),
  );
}

class _D20Painter extends CustomPainter {
  const _D20Painter({required this.face, required this.reveal,
    required this.success});
  final int face;
  final double reveal;
  final bool success;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w / 2, h / 2);
    final bright = success ? const Color(0xFF73F5CE) : const Color(0xFFFFD896);
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        bright.withOpacity(.16 + .28 * reveal),
        const Color(0x00000000),
      ]).createShader(Rect.fromCircle(center: c, radius: w * .55));
    canvas.drawCircle(c, w * .55, glow);

    Offset p(double x, double y) => Offset(w * x, h * y);
    final top = p(.50, .045);
    final upperLeft = p(.18, .19);
    final upperRight = p(.82, .19);
    final left = p(.055, .49);
    final right = p(.945, .49);
    final lowerLeft = p(.24, .81);
    final lowerRight = p(.76, .81);
    final bottom = p(.50, .975);
    final a = p(.50, .28);
    final b = p(.30, .51);
    final d = p(.70, .51);
    final e = p(.50, .73);

    Path polygon(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final pt in pts.skip(1)) path.lineTo(pt.dx, pt.dy);
      return path..close();
    }

    final outline = polygon([
      top, upperRight, right, lowerRight, bottom,
      lowerLeft, left, upperLeft,
    ]);
    canvas.drawShadow(outline, const Color(0xFF000000), 20, true);
    canvas.drawPath(outline, Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [Color(0xFF428FA6), Color(0xFF14516D), Color(0xFF10263F)],
      ).createShader(Rect.fromLTWH(0, 0, w, h)));

    final facets = <List<Offset>>[
      [top, upperLeft, a], [top, a, upperRight],
      [upperLeft, left, b], [upperLeft, b, a],
      [upperRight, a, d], [upperRight, d, right],
      [left, lowerLeft, b], [b, lowerLeft, e],
      [a, b, e], [a, e, d], [d, e, lowerRight],
      [right, d, lowerRight], [lowerLeft, bottom, e],
      [e, bottom, lowerRight],
    ];
    const palette = [
      Color(0xFF65AFBB), Color(0xFF478EAD), Color(0xFF1B5773),
      Color(0xFF38859A), Color(0xFF307B8E), Color(0xFF17435E),
      Color(0xFF123752), Color(0xFF306A87), Color(0xFF26667A),
      Color(0xFF163A55), Color(0xFF22536E), Color(0xFF103249),
      Color(0xFF18415B), Color(0xFF102B44),
    ];
    for (var i = 0; i < facets.length; i++) {
      final path = polygon(facets[i]);
      canvas.drawPath(path, Paint()..color = palette[i]);
      canvas.drawPath(path, Paint()
        ..color = const Color(0xFFD8EFF2).withOpacity(.29)
        ..style = PaintingStyle.stroke..strokeWidth = 1.45);
    }
    canvas.drawPath(outline, Paint()
      ..color = const Color(0xFFFFE2A6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeJoin = StrokeJoin.round);
    canvas.drawPath(outline, Paint()
      ..color = const Color(0xFF020E1C)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1);

    final center = p(.50, .52);
    canvas.drawCircle(center, w * .154, Paint()
      ..color = const Color(0xFF0B243C).withOpacity(.85));
    canvas.drawCircle(center, w * .151, Paint()
      ..color = const Color(0xFFFFE7B8).withOpacity(.58)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke);
    final label = TextPainter(
      text: TextSpan(text: face == 0 ? '?' : '$face', style: const TextStyle(
        color: Color(0xFFFFF1D9), fontSize: 58,
        fontWeight: FontWeight.w900,
        shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
      )),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, center - Offset(label.width / 2, label.height / 2));

    // Destellos que se expanden al revelar el resultado.
    if (reveal > 0) {
      for (var i = 0; i < 12; i++) {
        final angle = i * 2 * math.pi / 12;
        final distance = 92 + 45 * Curves.easeOut.transform(reveal);
        final pos = c + Offset(math.cos(angle), math.sin(angle)) * distance;
        final alpha = math.sin(reveal * math.pi).clamp(0, 1).toDouble();
        final spark = Paint()..color = bright.withOpacity(alpha * .9);
        canvas.drawCircle(pos, (i.isEven ? 3.2 : 2) * alpha, spark);
        canvas.drawLine(pos + const Offset(-5, 0), pos + const Offset(5, 0),
          spark..strokeWidth = 1.4 * alpha);
        canvas.drawLine(pos + const Offset(0, -5), pos + const Offset(0, 5), spark);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _D20Painter old) =>
      old.face != face || old.reveal != reveal || old.success != success;
}
