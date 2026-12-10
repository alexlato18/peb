import 'package:flutter/material.dart';
import '../widgets/fish_sprite.dart';
import '../../data/profile_repository.dart';
import '../models/fish_definitions.dart';
import '../models/fish_models.dart';
import '../repositories/fish_repository.dart';
import 'fish_editor_screen.dart';

class FishPackScreen extends StatefulWidget {
  const FishPackScreen({
    super.key,
    required this.currentProfileId,
    required this.profileRepository,
    required this.fishRepository,
  });

  final String currentProfileId;
  final ProfileRepository profileRepository;
  final FishRepository fishRepository;

  @override
  State<FishPackScreen> createState() => _FishPackScreenState();
}

class _FishPackScreenState extends State<FishPackScreen> {
  late Future<List<FishInstance>> _futureOptions;
  bool _loadingAction = false;

  @override
  void initState() {
    super.initState();
    _futureOptions = widget.fishRepository.generatePackOptions(widget.currentProfileId);
  }
  
  Future<void> _keepFish(FishInstance fish) async {
  final editedFish = await Navigator.push<FishInstance>(
    context,
    MaterialPageRoute(
      builder: (_) => FishEditorScreen(
        fish: fish,
        profileId: widget.currentProfileId,
      ),
    ),
  );

  if (editedFish == null) return;

  setState(() => _loadingAction = true);

  try {
    await widget.fishRepository.claimFish(
      profileId: widget.currentProfileId,
      fish: editedFish,
      addToOwnFishbowl: true,
    );

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Animal añadido a tu granja.')),
    );
  } catch (e) {
    if (!mounted) return;
    setState(() => _loadingAction = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$e')),
    );
  }
}

  Future<void> _sendFish(FishInstance fish) async {
  final editedFish = await Navigator.push<FishInstance>(
    context,
    MaterialPageRoute(
      builder: (_) => FishEditorScreen(
        fish: fish,
        profileId: widget.currentProfileId,
      ),
    ),
  );

  if (editedFish == null) return;

  final profiles = await widget.profileRepository.watchProfiles().first;
  final others = profiles.where((p) => p.id != widget.currentProfileId).toList();

  if (!mounted) return;

  final selectedProfileId = await showDialog<String>(
    context: context,
    builder: (context) {
      return SimpleDialog(
        title: const Text('Enviar a...'),
        children: [
          for (final profile in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, profile.id),
              child: Text(profile.name),
            ),
        ],
      );
    },
  );

  if (selectedProfileId == null) return;

  setState(() => _loadingAction = true);

  try {
    await widget.fishRepository.sendFishToProfile(
      fromProfileId: widget.currentProfileId,
      toProfileId: selectedProfileId,
      fish: editedFish,
    );

    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Animal enviado a la granja.')),
    );
  } catch (e) {
    if (!mounted) return;
    setState(() => _loadingAction = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$e')),
    );
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF14251D),
      appBar: AppBar(
        title: const Text('Sobre de la granja',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.25)),
        backgroundColor: const Color(0xFF14251D),
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<List<FishInstance>>(
        future: _futureOptions,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '${snap.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            );
          }

          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final options = snap.data!;

          return Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'CINCO ANIMALES · UNA ELECCIÓN\nPersonaliza el animal, graba su voz y envíalo a tu granja o a la de otro miembro.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: options.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.68,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemBuilder: (context, index) {
                    final fish = options[index];
                    return FishOptionCard(
                      fish: fish,
                      disabled: _loadingAction,
                      onKeep: () => _keepFish(fish),
                      onSend: () => _sendFish(fish),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class FishOptionCard extends StatelessWidget {
  const FishOptionCard({
    super.key,
    required this.fish,
    required this.disabled,
    required this.onKeep,
    required this.onSend,
  });

  final FishInstance fish;
  final bool disabled;
  final VoidCallback onKeep;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final definition = getFishDefinitionById(fish.fishId);

    return Card(
      color: const Color(0xFF23352C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: _rarityColor(definition.rarity),
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Expanded(
              child: FishSprite(fish: fish),
            ),
            const SizedBox(height: 8),
            Text(
              definition.name,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              _rarityText(definition.rarity),
              style: TextStyle(
                color: _rarityColor(definition.rarity),
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              _modsText(fish),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: disabled ? null : onKeep,
                    style: ElevatedButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 2),
  minimumSize: const Size(0, 38),
),
                    
child: const FittedBox(
  fit: BoxFit.scaleDown,
  child: Text(
    'Granja',
    maxLines: 1,
    softWrap: false,
  ),
),

                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ElevatedButton(
                    onPressed: disabled ? null : onSend,
                    style: ElevatedButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 2),
  minimumSize: const Size(0, 38),
),
                    
child: const FittedBox(
  fit: BoxFit.scaleDown,
  child: Text(
    'Enviar',
    maxLines: 1,
    softWrap: false,
  ),
),

                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _modsText(FishInstance fish) {
    final parts = <String>[];

    if (fish.shiny) parts.add('SHINY');
    parts.addAll(fish.modifiers.map((e) => e.toUpperCase()));

    return parts.isEmpty ? 'Normal' : parts.join(' · ');
  }

  String _rarityText(FishRarity rarity) {
    switch (rarity) {
      case FishRarity.comun:
        return 'COMÚN';
      case FishRarity.pocoComun:
        return 'POCO COMÚN';
      case FishRarity.epico:
        return 'ÉPICO';
      case FishRarity.legendario:
        return 'LEGENDARIO';
    }
  }

  Color _rarityColor(FishRarity rarity) {
    switch (rarity) {
      case FishRarity.comun:
        return Colors.grey;
      case FishRarity.pocoComun:
        return Colors.blueAccent;
      case FishRarity.epico:
        return Colors.purpleAccent;
      case FishRarity.legendario:
        return Colors.orangeAccent;
    }
  }
}

/// Alias visual para código externo que todavía use FishImage.
class FishImage extends StatelessWidget {
  const FishImage({super.key, required this.instance});
  final FishInstance instance;

  @override
  Widget build(BuildContext context) => FishSprite(fish: instance);
}
