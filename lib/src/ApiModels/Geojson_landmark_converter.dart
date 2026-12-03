
import 'package:data_repository/data_repository.dart';

import 'GlobalAppGeoJsonDataModel.dart';
import 'landmark.dart';

class GeoJsonLandmarkConverter {
  static List<Landmarks> convert({
    required GlobalAppGeoJsonDataModel response,
  }) {
    final features = response.data ?? [];

    return features
        .where((element) => (element.geometry?.type == 'Point' && element.properties?["type"]!="Centroid"))
        .map((element) {
      final properties = element.properties ?? {};

      final animalRef = properties['animalRef'];

      final keywords = <String>[
        ..._toStringList(properties['keywords']),
        ..._localizedValues(animalRef, 'common_name'),
        ..._localizedValues(animalRef, 'render_name'),
      ];

      final coordinates = element.geometry?.coordinates;
      final localCoordinates = element.geometry?.coordinatesLocal;

      // GeoJSON Point coordinates: [longitude, latitude]
      final longitude = _pointValue(coordinates, 0);
      final latitude = _pointValue(coordinates, 1);

      final localX = _pointValue(localCoordinates, 0);
      final localY = _pointValue(localCoordinates, 1);

      final languageCode = 'en';

      final name = _localizedValue(
        properties['renderNameLocal'],
        languageCode,
      ) ??
          _localizedValue(
            properties['nameLocal'],
            languageCode,
          ) ??
          properties['name']?.toString();

      final imageFile = properties['imageFile'];

      final Map<String, dynamic> json = {
        "element": {
          "type": "Global",
          "subType": properties['type'],
        },

        "properties": {
          "nonWalkableGrids": [],
          "flr_dist_matrix": [],
          "keywords": keywords,
          "frConn": [],
          "clickedPoints": [],
          "polygonId": [],

          "centroid": properties['centroid'],
          "description": properties['description'],

          "polygonExist":
          element.associatedPolygons?.isNotEmpty ?? false,

          "polyId": element.associatedPolygons?.isNotEmpty == true
              ? element.associatedPolygons!.first
              : null,

          "latitude": latitude?.toString(),
          "doorLat": latitude?.toString(),

          "node": null,

          "longitude": longitude?.toString(),
          "doorLng": longitude?.toString(),

          "media": properties['media'],

          "jumperBeacons": properties['jumperBeacons'],
          "connectedJumpers": properties['connectedJumpers'],
          "jumperInstruction": properties['jumperInstruction'],

          "color": properties['fillColor'],

          "animalRef": properties['animalRef'],
          "doctorRef": properties['doctorRef'],
          "stopRef": properties['stopRef'],
          "poiRef": properties['poiRef'],
          "galleryRef": properties['galleryRef'],
          "exhibitorRef": properties['exhibitorRef'],
          "eventSessionRef": properties['eventSessionRef'],
          "outletRef": properties['outletRef'],

          "logo": imageFile != null
              ? '${DataRepository.instance.config.baseUrl}/uploads/$imageFile'
              : null,

          "groupName": properties['groupName'],
          "hideElement": properties['hideElement'],
          "clientId": properties['clientId'],
        },

        "_id": element.id,
        "building_ID": element.buildingID,

        "coordinateX": localX,
        "coordinateY": localY,

        "doorX": localX,
        "doorY": localY,

        "type": element.type,
        "floor": properties['level'] ?? 0,

        "name": name,

        // These are not available in the feature data.
        // Populate them later if your application needs them.
        "buildingName": null,
        "venueName": null,
      };

      return Landmarks.fromJson(json);
    }).toList();
  }

  static dynamic _pointValue(
      List<List<dynamic>>? coordinates,
      int index,
      ) {
    if (coordinates == null ||
        coordinates.isEmpty ||
        coordinates.first.length <= index) {
      return null;
    }

    return coordinates.first[index];
  }

  static List<String> _toStringList(dynamic value) {
    if (value is Map) {
      return value.values
          .where((e) => e != null)
          .map((e) => e.toString())
          .toList();
    }

    if (value is Iterable) {
      return value
          .where((e) => e != null)
          .map((e) => e.toString())
          .toList();
    }

    return [];
  }

  static List<String> _localizedValues(
      dynamic ref,
      String key,
      ) {
    if (ref is! Map) return [];

    return _toStringList(ref[key]);
  }

  static String? _localizedValue(
      dynamic value,
      String languageCode,
      ) {
    if (value is Map) {
      return value[languageCode]?.toString();
    }

    return null;
  }
}
