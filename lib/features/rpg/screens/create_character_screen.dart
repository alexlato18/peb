import 'package:flutter/material.dart';

import '../models/character_class.dart';
import '../services/rpg_character_service.dart';

class CreateCharacterScreen extends StatefulWidget {
  const CreateCharacterScreen({
    super.key,
    required this.currentProfileId,
  });

  final String currentProfileId;

  @override
  State<CreateCharacterScreen> createState() => _CreateCharacterScreenState();
}

class _CreateCharacterScreenState extends State<CreateCharacterScreen> {
  final RpgCharacterService _characterService = RpgCharacterService();

  CharacterClass? _selectedClass;
  bool _loading = false;

  Future<void> _createCharacter() async {
    final selectedClass = _selectedClass;

    if (selectedClass == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona una clase.'),
        ),
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      await _characterService.createCharacter(
        userId: widget.currentProfileId,
        characterClass: selectedClass,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Personaje creado.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error creando personaje: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Widget _classCard(CharacterClass characterClass) {
    final selected = _selectedClass == characterClass;

    return Card(
      elevation: selected ? 5 : 1,
      color: selected ? Colors.amber.shade100 : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _loading
            ? null
            : () {
                setState(() {
                  _selectedClass = characterClass;
                });
              },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                child: Text(
                  characterClass.displayName.characters.first,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      characterClass.displayName,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(characterClass.description),
                  ],
                ),
              ),
              if (selected) const Icon(Icons.check_circle),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Card(
          elevation: 3,
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              children: [
                Icon(Icons.shield, size: 54),
                SizedBox(height: 12),
                Text(
                  'Crea tu personaje RPG',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 8),
                Text(
                  'Cada perfil de PEB tendrá su propio personaje, monedas, inventario y progreso.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _classCard(CharacterClass.warrior),
        _classCard(CharacterClass.archer),
        _classCard(CharacterClass.bard),
        _classCard(CharacterClass.rogue),
        _classCard(CharacterClass.mage),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: _loading ? null : _createCharacter,
          icon: const Icon(Icons.play_arrow),
          label: Text(_loading ? 'Creando...' : 'Crear personaje'),
        ),
      ],
    );
  }
}