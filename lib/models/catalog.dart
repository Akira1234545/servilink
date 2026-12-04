import 'package:latlong2/latlong.dart';

typedef RecordData = Map<String, dynamic>;

class Service {
  Service(this.row);
  final RecordData row;

  String get id => row['id'] as String;
  String get owner => row['professional_id'] as String;
  String get title => row['title'] as String;
  String get description => row['description'] as String;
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
