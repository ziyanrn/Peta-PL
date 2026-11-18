import 'dart:math' as math;

import 'package:flutter/material.dart';

class CampusMapCalibration {
  const CampusMapCalibration({
    required this.westLongitude,
    required this.eastLongitude,
    required this.northLatitude,
    required this.southLatitude,
    required this.mapSize,
    required this.mapInset,
  }) : assert(westLongitude < eastLongitude),
       assert(southLatitude < northLatitude);

  final double westLongitude;
  final double eastLongitude;
  final double northLatitude;
  final double southLatitude;
  final Size mapSize;
  final double mapInset;

  bool contains({
    required double latitude,
    required double longitude,
  }) =>
      longitude >= westLongitude &&
      longitude <= eastLongitude &&
      latitude >= southLatitude &&
      latitude <= northLatitude;

  Offset? project({
    required double latitude,
    required double longitude,
  }) {
    if (!contains(latitude: latitude, longitude: longitude)) return null;
    return Offset(
      (longitude - westLongitude) /
              (eastLongitude - westLongitude) *
              mapSize.width -
          mapInset,
      (northLatitude - latitude) /
              (northLatitude - southLatitude) *
              mapSize.height -
          mapInset,
    );
  }

  double accuracyRadiusInMapUnits({
    required double latitude,
    required double accuracyMeters,
  }) {
    final latitudeRadians = latitude * math.pi / 180;
    final eastWestMeters =
        (eastLongitude - westLongitude) *
        111320 *
        math.cos(latitudeRadians);
    final northSouthMeters = (northLatitude - southLatitude) * 111320;
    final mapUnitsPerMeter =
        (mapSize.width / eastWestMeters + mapSize.height / northSouthMeters) /
        2;
    return accuracyMeters * mapUnitsPerMeter;
  }
}
