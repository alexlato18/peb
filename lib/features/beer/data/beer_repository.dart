import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../models/beer_models.dart';

/// Lecturas públicas dentro de PEB; TODAS las escrituras de datos van por Cloud Functions.
/// Se usa la región ya establecida en PEB (europe-west1).
class BeerRepository {
  BeerRepository({FirebaseFirestore? firestore, FirebaseStorage? storage,
    FirebaseFunctions? functions})
    : db = firestore ?? FirebaseFirestore.instance,
      storage = storage ?? FirebaseStorage.instance,
      functions = functions ?? FirebaseFunctions.instanceFor(region: 'europe-west1');

  final FirebaseFirestore db;
  final FirebaseStorage storage;
  final FirebaseFunctions functions;
  final Map<String, Future<String?>> _urlCache = {};

  CollectionReference<Map<String, dynamic>> get catalog =>
      db.collection('groups/peb/beer_catalog');
  CollectionReference<Map<String, dynamic>> get stats =>
      db.collection('groups/peb/beer_stats');
  CollectionReference<Map<String, dynamic>> tastingRef(String profileId) =>
      db.collection('groups/peb/profiles/$profileId/beer_tastings');

  Stream<List<BeerEntry>> watchCatalog() => catalog.orderBy('searchName')
      .snapshots().map((s) => s.docs.map(BeerEntry.fromDoc).toList());

  Stream<Set<String>> watchUnlocked(String profileId) =>
      db.collection('groups/peb/profiles/$profileId/beer_unlocks')
        .snapshots().map((s) => s.docs.map((d) => d.id).toSet());

  Stream<List<BeerTasting>> watchTastings(String profileId, String beerId) =>
      tastingRef(profileId).where('beerId', isEqualTo: beerId).snapshots()
          .map((s) => s.docs.map(BeerTasting.fromDoc).toList()
            ..sort((a, b) => b.dateKey.compareTo(a.dateKey)));

  Stream<List<BeerReview>> watchReviews(String beerId) =>
      db.collection('groups/peb/beer_reviews/$beerId/members')
        .snapshots().map((s) => s.docs.map(BeerReview.fromDoc).toList()
          ..sort((a,b) => b.rating.compareTo(a.rating)));

  Stream<List<BeerStats>> watchStats() => stats.snapshots()
      .map((s) => s.docs.map(BeerStats.fromDoc).toList());

  Future<String> createBeer({required String profileId, required String name,
    required String brewery, required String countryCode, String? style,
    double? abv}) async {
    final result = await functions.httpsCallable('pebBeerCreate').call({
      'profileId': profileId, 'name': name.trim(), 'brewery': brewery.trim(),
      'countryCode': countryCode, 'style': style?.trim(), 'abv': abv,
    });
    return (result.data as Map)['beerId'] as String;
  }

  Future<void> saveTasting({required String profileId, required String tastingId,
    required String beerId, required double rating, required String dateKey,
    required String place, required String comment, String? photoExt}) async {
    await functions.httpsCallable('pebBeerSaveTasting').call({
      'profileId': profileId, 'tastingId': tastingId, 'beerId': beerId,
      'rating': rating, 'dateKey': dateKey, 'place': place.trim(),
      'comment': comment.trim(), 'photoExt': photoExt,
    });
  }

  Future<void> deleteTasting({required String profileId,required String tastingId}) async {
    await functions.httpsCallable('pebBeerDeleteTasting')
        .call({'profileId': profileId, 'tastingId': tastingId});
  }

  Future<void> setCatalogCover({required String profileId,
    required String beerId,required String extension}) async {
    await functions.httpsCallable('pebBeerSetCover').call({
      'profileId': profileId,'beerId': beerId, 'extension':extension,
    });
  }

  Future<String> uploadTastingPhoto(String profileId, String tastingId,
      XFile file) async {
    final ext = _imageExtension(file.name);
    final imageFile = File(file.path);
    if (await imageFile.length() > 5 * 1024 * 1024) {
      throw StateError('La imagen supera el límite de 5 MB.');
    }
    final path = 'groups/peb/beer_tastings/$profileId/$tastingId.$ext';
    await storage.ref(path).putFile(imageFile,
      SettableMetadata(contentType: _contentType(ext)));
    _urlCache.remove(path);
    return ext;
  }

  Future<String> uploadCatalogCover(String profileId, String beerId,
      XFile file) async {
    final ext = _imageExtension(file.name);
    final imageFile = File(file.path);
    if (await imageFile.length() > 5 * 1024 * 1024) {
      throw StateError('La imagen supera el límite de 5 MB.');
    }
    final path = 'groups/peb/beer_covers/$profileId/$beerId.$ext';
    await storage.ref(path).putFile(imageFile,
      SettableMetadata(contentType: _contentType(ext)));
    _urlCache.remove(path);
    await setCatalogCover(profileId: profileId,beerId:beerId,extension:ext);
    return path;
  }

  String _imageExtension(String name) {
    final ext = name.split('.').last.toLowerCase();
    if (!const ['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
      throw StateError('Utiliza una imagen JPG, PNG o WebP.');
    }
    return ext;
  }
  String _contentType(String ext) => ext == 'png' ? 'image/png'
    : ext == 'webp' ? 'image/webp' : 'image/jpeg';

  Future<String?> resolveImage(String? path) {
    if (path == null || path.isEmpty) return Future.value(null);
    return _urlCache.putIfAbsent(path, () async {
      try { return await storage.ref(path).getDownloadURL(); }
      catch (_) { return null; }
    });
  }
}
