
import 'dart:convert';
import 'dart:developer' as developers;

import 'package:data_repository/data_repository.dart';
import 'package:flutter/cupertino.dart';

import '../ApiModels/Geojson_landmark_converter.dart';
import '../ApiModels/GlobalAppGeoJsonDataModel.dart';
import '../ApiModels/landmark.dart';

class GlobalGeoJSONVenueAPI {
  Future<Map<String, dynamic>?> getGeoJSONData(
      String venueName,
      ) async {
    try {
      final repository = DataRepository.instance;
      final venue = repository.venue;

      final response = await venue.fetch(
        VenueData.venueGeoJson,
        venueName,
        store: false,
      );
      if (response is Map<String, dynamic>) {
        return response;
      }



      return null;
    } catch (e) {
      print('GeoJSON API error: $e');
      return null;
    }
  }

  List<Landmarks> catalyticConverter(Map<dynamic,dynamic> apiResponse){
    final GlobalAppGeoJsonDataModel response =
    GlobalAppGeoJsonDataModel.fromJson(apiResponse);
    return GeoJsonLandmarkConverter.convert(
      response: response,
    );
  }
}
