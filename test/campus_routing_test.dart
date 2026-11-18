import 'package:flutter_test/flutter_test.dart';
import 'package:peta_pl/campus_routing.dart';

void main() {
  test(
    'rute mengikuti jaringan jalan dari gerbang belakang ke Masjid Albana',
    () {
      final route = CampusRoadNetwork.findRoute(
        start: const Offset(239, 56),
        startName: 'Gerbang Belakang',
        destination: const Offset(585, 675),
        destinationName: 'Masjid Albana',
      );

      expect(route, isNotNull);
      expect(route!.distance, greaterThan(500));
      expect(route.points, contains(const Offset(239, 255)));
      expect(route.points, contains(const Offset(460, 687)));
      expect(route.steps.length, greaterThan(2));
      expect(route.steps.first.instruction, contains('Gerbang Belakang'));
      expect(route.steps.last.instruction, contains('Masjid Albana'));
    },
  );

  test('rute ke gerbang depan mengikuti belokan jalan yang tergambar', () {
    final route = CampusRoadNetwork.findRoute(
      start: const Offset(239, 56),
      startName: 'Gerbang Belakang',
      destination: const Offset(592, 840),
      destinationName: 'Gerbang Depan',
    );

    expect(route, isNotNull);
    expect(route!.points, contains(const Offset(592, 687)));
  });

  test('lokasi yang jauh dari jalan kampus tidak mendapat rute palsu', () {
    final route = CampusRoadNetwork.findRoute(
      start: const Offset(358, 136),
      startName: 'Kawasan Peternakan',
      destination: const Offset(585, 675),
      destinationName: 'Masjid Albana',
    );

    expect(route, isNull);
  });

  test('rute pada satu ruas jalan mengikuti geometri ruas tersebut', () {
    final route = CampusRoadNetwork.findRoute(
      start: const Offset(239, 80),
      startName: 'Titik awal',
      destination: const Offset(239, 170),
      destinationName: 'Titik tujuan',
    );

    expect(route, isNotNull);
    expect(route!.distance, closeTo(90, 0.1));
    expect(route.points.first.dx, closeTo(239, 0.1));
    expect(route.points.last.dx, closeTo(239, 0.1));
    expect(route.steps, hasLength(3));
  });

  test('rute memuat jalur akses dari titik awal dan tujuan', () {
    final route = CampusRoadNetwork.findRoute(
      start: const Offset(239, 80),
      startName: 'Titik awal',
      destination: const Offset(585, 675),
      destinationName: 'Masjid Albana',
    );

    expect(route, isNotNull);
    expect(route!.points.first, const Offset(239, 80));
    expect(route.points.last, const Offset(585, 675));
    expect(route.startAccessDistance, lessThanOrEqualTo(55));
    expect(route.destinationAccessDistance, lessThanOrEqualTo(55));
  });

  test('akses gedung tersambung ke simpul jalan kampus', () {
    final route = CampusRoadNetwork.findRoute(
      start: const Offset(530, 568),
      startName: 'Gedung H',
      destination: const Offset(585, 675),
      destinationName: 'Masjid Albana',
    );

    expect(route, isNotNull);
    expect(route!.points.first, const Offset(530, 568));
    expect(route.points.last, const Offset(585, 675));
    expect(route.startAccessPoint, isNot(const Offset(530, 568)));
    expect(route.destinationAccessPoint, isNot(const Offset(585, 675)));
  });

  test('rute gedung ke gedung tidak memotong jaringan jalan kampus', () {
    final route = CampusRoadNetwork.findRoute(
      start: const Offset(421, 580),
      startName: 'Gedung GSG',
      destination: const Offset(530, 568),
      destinationName: 'Gedung H',
    );

    expect(route, isNotNull);
    expect(route!.roadPoints, isNotEmpty);
    expect(route.roadPoints.first, isNot(const Offset(421, 580)));
    expect(route.roadPoints.last, isNot(const Offset(530, 568)));
  });

  test('rute antar gedung tetap berada pada simpul dan ruas jalan', () {
    final route = CampusRoadNetwork.findRoute(
      start: const Offset(530, 568),
      startName: 'Gedung H',
      destination: const Offset(585, 675),
      destinationName: 'Masjid Albana',
    );

    expect(route, isNotNull);
    for (final point in route!.roadPoints) {
      expect(point.dx, greaterThanOrEqualTo(0));
      expect(point.dy, greaterThanOrEqualTo(0));
    }
  });
}
