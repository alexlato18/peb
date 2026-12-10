import 'package:flutter/material.dart';

import '../../../data/profile_repository.dart';
import '../../../models/profile.dart';
import '../models/rogue_steal_model.dart';
import '../services/rogue_service.dart';

class RogueStealScreen extends StatefulWidget {
  const RogueStealScreen({
    super.key,
    required this.currentProfileId,
    required this.profileRepository,
  });

  final String currentProfileId;
  final ProfileRepository profileRepository;

  @override
  State<RogueStealScreen> createState() => _RogueStealScreenState();
}

class _RogueStealScreenState extends State<RogueStealScreen> {
  final RogueService _rogueService = RogueService();

  Profile? _selectedTarget;
  bool _loading = false;
  RogueStealModel? _lastSteal;

  Future<void> _steal() async {
    final target = _selectedTarget;

    if (target == null) {
      _showError('Selecciona un usuario.');
      return;
    }

    if (target.id == widget.currentProfileId) {
      _showError('No puedes robarte a ti mismo.');
      return;
    }

    setState(() {
      _loading = true;
      _lastSteal = null;
    });

    try {
      final steal = await _rogueService.stealFromUser(
        rogueUserId: widget.currentProfileId,
        targetUserId: target.id,
      );

      if (!mounted) return;

      setState(() {
        _lastSteal = steal;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            steal.coinsStolen == 0 ? 'Un Escudo Rogue ha bloqueado tu habilidad. Cuenta como utilizada.' :
            'Has robado ${steal.coinsStolen} monedas a ${target.name}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showError(e);
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error: $error'),
      ),
    );
  }

  Widget _buildAlreadyUsedCard(RogueStealModel steal) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(
              Icons.lock,
              size: 52,
            ),
            const SizedBox(height: 12),
            const Text(
              'Robo semanal usado',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text('Objetivo: ${steal.targetUserId}'),
            Text(steal.coinsStolen == 0 ? 'Robo bloqueado / sin recompensa' :
              'Monedas robadas: ${steal.coinsStolen}'),
            Text('Semana: ${steal.weekKey}'),
          ],
        ),
      ),
    );
  }

  Widget _buildStealForm() {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Robo semanal',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Selecciona el usuario al que quieres robar. '
              'Solo puedes hacerlo una vez por semana.',
            ),
            const SizedBox(height: 16),
            StreamBuilder<List<Profile>>(
              stream: widget.profileRepository.watchProfiles(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (snapshot.hasError) {
                  return Text(
                    'Error cargando usuarios: ${snapshot.error}',
                  );
                }

                final profiles = (snapshot.data ?? [])
                    .where((profile) => profile.id != widget.currentProfileId)
                    .toList();

                if (profiles.isEmpty) {
                  return const Text('No hay usuarios disponibles.');
                }

                final selectedStillExists = _selectedTarget == null
                    ? null
                    : profiles.any((profile) => profile.id == _selectedTarget!.id)
                        ? profiles.firstWhere(
                            (profile) => profile.id == _selectedTarget!.id,
                          )
                        : null;

                return DropdownButtonFormField<Profile>(
                  value: selectedStillExists,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Usuario objetivo',
                    border: OutlineInputBorder(),
                  ),
                  items: profiles.map((profile) {
                    return DropdownMenuItem<Profile>(
                      value: profile,
                      child: Text(
                        profile.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: _loading
                      ? null
                      : (value) {
                          setState(() {
                            _selectedTarget = value;
                          });
                        },
                );
              },
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _loading ? null : _steal,
              icon: const Icon(Icons.visibility_off),
              label: _loading
                  ? const Text('Robando...')
                  : const Text('Robar monedas'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(RogueStealModel steal) {
    return Card(
      elevation: 3,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(
              Icons.check_circle,
              size: 52,
            ),
            const SizedBox(height: 12),
            const Text(
              'Robo realizado',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(steal.coinsStolen == 0 ? 'Escudo Rogue activado: no has robado monedas.' :
              'Has robado ${steal.coinsStolen} monedas.'),
            Text('Objetivo: ${steal.targetUserId}'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rogue'),
      ),
      body: StreamBuilder<RogueStealModel?>(
        stream: _rogueService.watchThisWeekSteal(widget.currentProfileId),
        builder: (context, snapshot) {
          final alreadyUsed = snapshot.data;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (alreadyUsed != null)
                _buildAlreadyUsedCard(alreadyUsed)
              else
                _buildStealForm(),
              if (_lastSteal != null) ...[
                const SizedBox(height: 16),
                _buildResultCard(_lastSteal!),
              ],
            ],
          );
        },
      ),
    );
  }
}