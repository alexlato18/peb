import 'dart:async';
import 'package:flutter/material.dart';

import '../models/character_class.dart';
import '../models/rpg_character_model.dart';
import '../services/archer_quiver_service.dart';
import '../services/rpg_character_service.dart';

class ArcherQuiverScreen extends StatefulWidget {
  const ArcherQuiverScreen({super.key, required this.currentProfileId});
  final String currentProfileId;

  @override
  State<ArcherQuiverScreen> createState() => _ArcherQuiverScreenState();
}

class _ArcherQuiverScreenState extends State<ArcherQuiverScreen> {
  final ArcherQuiverService _quiver = ArcherQuiverService();
  final RpgCharacterService _characters = RpgCharacterService();
  late final Timer _midnightWatcher;
  late String _today;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _today = _quiver.todayKey();
    _midnightWatcher = Timer.periodic(const Duration(minutes: 1), (_) {
      final newDay = _quiver.todayKey();
      if (newDay != _today && mounted) setState(() => _today = newDay);
    });
  }

  @override
  void dispose() {
    _midnightWatcher.cancel();
    super.dispose();
  }

  Future<void> _shoot() async {
    if (_busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Disparar una flecha'),
        content: const Text(
          'Gastas una flecha para mandar un trago en la vida real. '
          'Si el objetivo es un Guerrero de nivel 20 o superior, '
          'se necesitan dos flechazos para que el efecto cuente.\n\n'
          'No se registra quién lo recibe. ¿Disparas?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.gps_fixed),
            label: const Text('Disparar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final remaining = await _quiver.shoot(widget.currentProfileId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Flecha disparada · Quedan $remaining para hoy.'),
      ));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('No se pudo disparar: $error'),
      ));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _body(RpgCharacterModel character) {
    if (character.characterClass != CharacterClass.archer) {
      return const Center(child: Text('Habilidad exclusiva del Arquero.'));
    }
    return StreamBuilder<ArcherQuiverState>(
      stream: _quiver.watchQuiver(widget.currentProfileId),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: SelectableText('Error de Firestore en el carcaj: ${snap.error}\n'
                'Revisa las reglas de archerQuivers.'),
          ));
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final total = character.archerDailyArrows;
        final remaining = snap.data!.remaining(capacity: total, todayKey: _today);
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const SizedBox(height: 12),
            const Icon(Icons.gps_fixed_rounded, size: 60, color: Color(0xFFD8BC78)),
            const SizedBox(height: 12),
            const Text('CARCAJ DEL ARQUERO',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w900,
                  letterSpacing: 2, color: Color(0xFFF0E1B8), fontSize: 22)),
            const SizedBox(height: 8),
            Text('Nivel ${character.level} · Recarga diaria',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1E3029),
                border: Border.all(color: const Color(0xFFBFA46A), width: 1.1),
                borderRadius: BorderRadius.circular(22),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 22)],
              ),
              child: Column(children: [
                Text('$remaining / $total',
                  style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900,
                      color: Color(0xFFFFDC86))),
                const Text('FLECHAS DISPONIBLES',
                  style: TextStyle(color: Colors.white70, letterSpacing: 2, fontSize: 11)),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center, spacing: 10, runSpacing: 10,
                  children: List.generate(total, (i) => AnimatedOpacity(
                    opacity: i < remaining ? 1 : .22,
                    duration: const Duration(milliseconds: 220),
                    child: Transform.rotate(
                      angle: -.65,
                      child: const Icon(Icons.arrow_upward_rounded,
                          size: 43, color: Color(0xFFFFDC86)),
                    ),
                  )),
                ),
              ]),
            ),
            const SizedBox(height: 26),
            FilledButton.icon(
              onPressed: _busy || remaining == 0 ? null : _shoot,
              icon: const Icon(Icons.gps_fixed),
              label: Text(_busy ? 'Disparando...' : 'DISPARAR UNA FLECHA'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD6AE5E),
                foregroundColor: const Color(0xFF14251F),
                minimumSize: const Size.fromHeight(56),
                textStyle: const TextStyle(fontWeight: FontWeight.w900,
                    letterSpacing: .5),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Una flecha = un trago IRL. Contra Guerreros de '
                'nivel 20 o superior hacen falta dos flechazos. '
                'Todo se resuelve entre colegas, sin guardar objetivos.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.5, color: Colors.white70)),
            const SizedBox(height: 16),
            const Text('El contador se restablece al cambiar de día.',
                textAlign: TextAlign.center,
                style: TextStyle(fontStyle: FontStyle.italic,
                    color: Color(0xFFD8BC78), fontSize: 12)),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF12211C),
    appBar: AppBar(
      title: const Text('Arquero'),
      backgroundColor: const Color(0xFF12211C),
      foregroundColor: const Color(0xFFF4DC9E),
    ),
    body: StreamBuilder<RpgCharacterModel?>(
      stream: _characters.watchCharacter(widget.currentProfileId),
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(child: Text('Error al leer el personaje: ${snap.error}'));
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return _body(snap.data!);
      },
    ),
  );
}
