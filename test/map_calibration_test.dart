import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peta_pl/map_calibration.dart';

void main() {
  const calibration = CampusMapCalibration(
    westLongitude: 105.2260,
    eastLongitude: 105.2335,
    northLatitude: -5.3524,
    southLatitude: -5.3608,
    mapSize: Size(840, 904),
    mapInset: 36,
  );

  test('kalibrasi memetakan batas dan pusat geografis ke denah', () {
    expect(
      calibration.project(latitude: -5.3524, longitude: 105.2260),
      const Offset(-36, -36),
    );
    expect(
      calibration.project(latitude: -5.3608, longitude: 105.2335),
      const Offset(804, 868),
    );
    final center = calibration.project(
      latitude: -5.3566,
      longitude: 105.22975,
    )!;
    expect(center.dx, closeTo(384, 0.001));
    expect(center.dy, closeTo(416, 0.001));
  });

  test('kalibrasi menolak koordinat di luar batas gambar peta', () {
    expect(
      calibration.project(latitude: -5.3500, longitude: 105.22975),
      isNull,
    );
  });

  test(
    'radius ketidakpastian GPS bertambah seiring akurasi yang lebih buruk',
    () {
      final accurateRadius = calibration.accuracyRadiusInMapUnits(
        latitude: -5.3566,
        accuracyMeters: 5,
      );
      final uncertainRadius = calibration.accuracyRadiusInMapUnits(
        latitude: -5.3566,
        accuracyMeters: 20,
      );

      expect(accurateRadius, greaterThan(0));
      expect(uncertainRadius, closeTo(accurateRadius * 4, 0.001));
    },
  );
}
