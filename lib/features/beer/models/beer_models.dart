import 'package:cloud_firestore/cloud_firestore.dart';

class BeerEntry {
  const BeerEntry({required this.id, required this.name, required this.brewery,
    required this.countryCode, required this.searchName, this.style,
    this.abv, this.coverPath, this.addedBy});
  final String id;
  final String name;
  final String brewery;
  final String countryCode;
  final String searchName;
  final String? style;
  final double? abv;
  final String? coverPath;
  final String? addedBy;

  factory BeerEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return BeerEntry(
      id: doc.id,
      name: (d['name'] ?? '') as String,
      brewery: (d['brewery'] ?? '') as String,
      countryCode: (d['countryCode'] ?? '') as String,
      searchName: (d['searchName'] ?? d['name'] ?? '') as String,
      style: d['style'] as String?,
      abv: (d['abv'] as num?)?.toDouble(),
      coverPath: d['coverPath'] as String?,
      addedBy: d['addedBy'] as String?,
    );
  }
}

class BeerTasting {
  const BeerTasting({required this.id, required this.beerId,
    required this.rating, required this.dateKey, required this.place,
    required this.comment, this.photoExt});
  final String id;
  final String beerId;
  final double rating;
  final String dateKey;
  final String place;
  final String comment;
  final String? photoExt;

  factory BeerTasting.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return BeerTasting(
      id: doc.id,
      beerId: (d['beerId'] ?? '') as String,
      rating: (d['rating'] as num? ?? 0).toDouble(),
      dateKey: (d['dateKey'] ?? '') as String,
      place: (d['place'] ?? '') as String,
      comment: (d['comment'] ?? '') as String,
      photoExt: d['photoExt'] as String?,
    );
  }

  String photoPath(String profileId) =>
      'groups/peb/beer_tastings/$profileId/$id.$photoExt';
}

class BeerReview {
  const BeerReview({required this.profileId, required this.rating,
    required this.tastingCount});
  final String profileId;
  final double rating;
  final int tastingCount;

  factory BeerReview.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return BeerReview(
      profileId: doc.id,
      rating: (d['rating'] as num? ?? 0).toDouble(),
      tastingCount: (d['tastingCount'] as num? ?? 0).toInt(),
    );
  }
}

class BeerStats {
  const BeerStats({required this.profileId, required this.unlockedTotal,
    required this.byCountry});
  final String profileId;
  final int unlockedTotal;
  final Map<String, int> byCountry;

  int countFor(String? country) => country == null
      ? unlockedTotal : (byCountry[country] ?? 0);

  factory BeerStats.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return BeerStats(
      profileId: doc.id,
      unlockedTotal: (d['unlockedTotal'] as num? ?? 0).toInt(),
      byCountry: ((d['byCountry'] as Map<String, dynamic>?) ?? {})
          .map((key, value) => MapEntry(key, (value as num).toInt())),
    );
  }
}
