import 'package:cloud_firestore/cloud_firestore.dart';

enum FishRarity { comun, pocoComun, epico, legendario }
enum FishModifier { da }

/// Conserva el nombre público FishInstance para no romper el Home de PEB.
/// Los nuevos campos del audio son opcionales: documentos sin audio siguen
/// funcionando con normalidad.
class FishInstance {
  final String id;
  final String fishId;
  final bool shiny;
  final double? shinyHue;
  final List<String> modifiers;
  final String ownerProfileId;
  final String? senderProfileId;
  final String? customImageUrl;
  final String? audioUrl;
  final String? audioStoragePath;
  final int? audioDurationSeconds;
  final Timestamp? obtainedAt;

  const FishInstance({
    required this.id,
    required this.fishId,
    required this.shiny,
    this.shinyHue,
    required this.modifiers,
    required this.ownerProfileId,
    this.senderProfileId,
    this.customImageUrl,
    this.audioUrl,
    this.audioStoragePath,
    this.audioDurationSeconds,
    this.obtainedAt,
  });

  FishInstance copyWith({
    String? id,
    String? fishId,
    bool? shiny,
    double? shinyHue,
    List<String>? modifiers,
    String? ownerProfileId,
    String? senderProfileId,
    String? customImageUrl,
    String? audioUrl,
    String? audioStoragePath,
    int? audioDurationSeconds,
    Timestamp? obtainedAt,
  }) => FishInstance(
        id: id ?? this.id,
        fishId: fishId ?? this.fishId,
        shiny: shiny ?? this.shiny,
        shinyHue: shinyHue ?? this.shinyHue,
        modifiers: modifiers ?? this.modifiers,
        ownerProfileId: ownerProfileId ?? this.ownerProfileId,
        senderProfileId: senderProfileId ?? this.senderProfileId,
        customImageUrl: customImageUrl ?? this.customImageUrl,
        audioUrl: audioUrl ?? this.audioUrl,
        audioStoragePath: audioStoragePath ?? this.audioStoragePath,
        audioDurationSeconds: audioDurationSeconds ?? this.audioDurationSeconds,
        obtainedAt: obtainedAt ?? this.obtainedAt,
      );

  factory FishInstance.fromMap(String id, Map<String, dynamic> data) {
    return FishInstance(
      id: id,
      fishId: (data['animalId'] ?? data['fishId'] ?? '') as String,
      shiny: data['shiny'] == true,
      shinyHue: (data['shinyHue'] as num?)?.toDouble(),
      modifiers: List<String>.from(data['modifiers'] ?? const []),
      ownerProfileId: (data['ownerProfileId'] ?? '') as String,
      senderProfileId: data['senderProfileId'] as String?,
      customImageUrl: data['customImageUrl'] as String?,
      audioUrl: data['audioUrl'] as String?,
      audioStoragePath: data['audioStoragePath'] as String?,
      audioDurationSeconds: (data['audioDurationSeconds'] as num?)?.toInt(),
      obtainedAt: data['obtainedAt'] as Timestamp?,
    );
  }

  Map<String, dynamic> toMap() => {
        'animalId': fishId,
        'fishId': fishId, // alias temporal para código antiguo.
        'shiny': shiny,
        'shinyHue': shinyHue,
        'modifiers': modifiers,
        'ownerProfileId': ownerProfileId,
        'senderProfileId': senderProfileId,
        'customImageUrl': customImageUrl,
        'audioUrl': audioUrl,
        'audioStoragePath': audioStoragePath,
        'audioDurationSeconds': audioDurationSeconds,
        'obtainedAt': FieldValue.serverTimestamp(),
      };

  Map<String, dynamic> toPendingMap() => {
        'id': id,
        'animalId': fishId,
        'fishId': fishId,
        'shiny': shiny,
        'shinyHue': shinyHue,
        'modifiers': modifiers,
        'ownerProfileId': ownerProfileId,
      };

  factory FishInstance.fromPendingMap(Map<String, dynamic> data) => FishInstance(
        id: (data['id'] ?? '') as String,
        fishId: (data['animalId'] ?? data['fishId'] ?? '') as String,
        shiny: data['shiny'] == true,
        shinyHue: (data['shinyHue'] as num?)?.toDouble(),
        modifiers: List<String>.from(data['modifiers'] ?? const []),
        ownerProfileId: (data['ownerProfileId'] ?? '') as String,
        obtainedAt: Timestamp.now(),
      );
}
