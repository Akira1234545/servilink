import 'package:latlong2/latlong.dart';

typedef RecordData = Map<String, dynamic>;

class Service {
  Service(this.row);
  final RecordData row;

  String get id => row['id'] as String;
  String get owner => row['professional_id'] as String;
  String get title => row['title'] as String;
  String get mode => row['service_mode'] as String? ?? 'unspecified';
  String get publicationState =>
      row['publication_state'] as String? ?? 'published';
  bool get isPublished => publicationState == 'published';
  String get description => row['description'] as String;
  String get area => row['service_area'] as String? ?? '';
  String get availability => row['availability'] as String? ?? '';
  Uri? get directoryUrl {
    final url = row['directory_url'] as String?;
    return url == null ? null : Uri.parse(url);
  }

  String get features => row['features'] as String? ?? '';
  List<String> get photoUrls =>
      (row['photo_urls'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .where(isServicePhotoUrl)
          .toList();
  String get professionalBio => row['profiles']['description'] as String? ?? '';
  String get specialty => row['profiles']['specialty'] as String? ?? '';
  int get categoryId => row['category_id'] as int;
  num? get price => row['price'] as num?;
  String get category => row['categories']['name'] as String;
  String get professional {
    final name = row['profiles']['full_name'] as String;
    return name.isEmpty ? 'Profesional de ServiLink' : name;
  }

  LatLng get location => LatLng(
    (row['latitude'] as num).toDouble(),
    (row['longitude'] as num).toDouble(),
  );
}

const serviceModes = {
  'unspecified': 'Por coordinar',
  'onsite': 'Presencial',
  'remote': 'Remoto',
  'hybrid': 'Presencial y remoto',
};

bool isServicePhotoUrl(String value) {
  if (RegExp(r'\s').hasMatch(value)) return false;
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.scheme == 'https' &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty;
}
