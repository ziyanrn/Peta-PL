import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:peta_pl/main.dart';
import 'package:peta_pl/map_page.dart';

void main() {
  testWidgets('beranda PETA-PL menampilkan pencarian dan peta interaktif', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());

    expect(find.text('PETA-PL'), findsOneWidget);
    expect(find.text('Jelajahi kampus,\nlebih mudah.'), findsOneWidget);
    expect(find.text('Buka peta'), findsOneWidget);
  });

  testWidgets('pencarian lokasi memfilter daftar gedung', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());

    await tester.enterText(find.byType(TextField), 'Gerbang');
    await tester.pumpAndSettle();

    expect(find.text('Gerbang Utama'), findsOneWidget);
  });

  testWidgets('aksi buka peta menampilkan denah kampus', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());

    await tester.tap(find.text('Buka peta'));
    await tester.pumpAndSettle();

    expect(find.text('Denah Kampus Polinela'), findsOneWidget);
  });

  testWidgets('lokasi pada denah membuka informasi tempat', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());
    await tester.tap(find.text('Buka peta'));
    await tester.pumpAndSettle();

    final location = find.text('Embung Polinela');
    await tester.ensureVisible(location);
    await tester.tap(location);
    await tester.pumpAndSettle();

    expect(
      find.text('Embung kampus Politeknik Negeri Lampung.'),
      findsOneWidget,
    );
  });

  testWidgets('marker gedung membuka detail ruangan per lantai', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());
    await tester.tap(find.text('Buka peta'));
    await tester.pumpAndSettle();

    final khd = find.text('Gedung Ki Hajar Dewantara (KHD)');
    await tester.ensureVisible(khd);
    await tester.tap(khd);
    await tester.pumpAndSettle();

    expect(find.text('Detail Gedung'), findsOneWidget);
    expect(find.text('Daftar Ruangan'), findsOneWidget);
    expect(find.text('Lantai 1'), findsOneWidget);
    expect(find.text('Administrasi'), findsOneWidget);
    expect(find.text('Bagian Kepegawaian'), findsOneWidget);
    expect(find.text('Area Pelayanan Administrasi'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Lantai 5'), findsOneWidget);
    expect(find.text('Pascasarjana'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Denah Kampus Polinela'), findsOneWidget);
  });

  testWidgets('denah memiliki kontrol zoom dan mempertahankan lokasi SFS', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());
    await tester.tap(find.text('Buka peta'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Perbesar peta'));
    await tester.tap(find.byTooltip('Perbesar peta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Perkecil peta'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Gedung Smart Food Security (SFS)'));
    await tester.tap(find.text('Gedung Smart Food Security (SFS)'));
    await tester.pumpAndSettle();

    expect(find.text('Gedung Seni (Gedung Terpadu)'), findsOneWidget);
    expect(find.text('Gedung Unit Layanan Terpadu (ULT)'), findsOneWidget);
  });

  testWidgets('drag peta tidak membuka marker dan reset mengembalikan posisi', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());
    await tester.tap(find.text('Buka peta'));
    await tester.pumpAndSettle();

    final map = find.byType(InteractiveViewer);
    await tester.ensureVisible(map);
    await tester.pumpAndSettle();
    final mapRect = tester.getRect(map);
    final controller = tester
        .widget<InteractiveViewer>(map)
        .transformationController!;

    await tester.dragFrom(mapRect.center, const Offset(70, 0));
    await tester.pumpAndSettle();

    expect(controller.value.storage[12], isNot(0));
    expect(find.text('Detail Gedung'), findsNothing);

    final currentScale = controller.value.getMaxScaleOnAxis();
    final translationX = controller.value.storage[12];
    final translationY = controller.value.storage[13];
    final embungMarker =
        mapRect.topLeft +
        Offset(
          translationX + mapRect.width * (323 + 36) / 840 * currentScale,
          translationY + mapRect.height * (242 + 36) / 904 * currentScale,
        );
    await tester.tapAt(embungMarker);
    await tester.pumpAndSettle();
    expect(
      find.text('Embung kampus Politeknik Negeri Lampung.'),
      findsOneWidget,
    );

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    final resetButton = find.byTooltip('Atur ulang tampilan peta');
    await tester.ensureVisible(resetButton);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    expect(controller.value.storage[0], 1);
    expect(controller.value.storage[5], 1);
    expect(controller.value.storage[12], 0);
    expect(controller.value.storage[13], 0);

    expect(find.text('Denah Kampus Polinela'), findsOneWidget);
  });

  testWidgets('pinch memperbesar denah dan meminta lokasi pengguna', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PetaPLApp());
    await tester.tap(find.text('Buka peta'));
    await tester.pumpAndSettle();

    final map = find.byType(InteractiveViewer);
    await tester.ensureVisible(map);
    await tester.pumpAndSettle();
    final controller = tester
        .widget<InteractiveViewer>(map)
        .transformationController!;

    final mapRect = tester.getRect(map);
    final firstFinger = await tester.createGesture(pointer: 1);
    final secondFinger = await tester.createGesture(pointer: 2);
    await firstFinger.down(mapRect.center - const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await secondFinger.down(mapRect.center + const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await firstFinger.moveBy(const Offset(-30, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await secondFinger.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 20));
    await firstFinger.up();
    await secondFinger.up();
    await tester.pumpAndSettle();

    expect(controller.value.getMaxScaleOnAxis(), greaterThan(1));
  });

  testWidgets('GPS menampilkan titik pengguna dan memusatkan peta', (
    WidgetTester tester,
  ) async {
    final position = Position(
      longitude: 105.22975,
      latitude: -5.3566,
      timestamp: DateTime(2026, 11, 12),
      accuracy: 8,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 0,
    );
    await tester.pumpWidget(
      MaterialApp(home: MapPage(positionProvider: () async => position)),
    );

    final locationButton = find.byTooltip('Lokasi saya');
    await tester.ensureVisible(locationButton);
    await tester.tap(locationButton);
    await tester.pumpAndSettle();

    expect(find.text('GPS ±8 m · perkiraan'), findsOneWidget);
    expect(
      find.textContaining(
        'Posisi di denah bersifat perkiraan; kalibrasi belum disurvei.',
      ),
      findsOneWidget,
    );
    final map = find.byType(InteractiveViewer);
    final controller = tester
        .widget<InteractiveViewer>(map)
        .transformationController!;
    expect(controller.value.getMaxScaleOnAxis(), greaterThanOrEqualTo(2));

    final resetButton = find.byTooltip('Atur ulang tampilan peta');
    await tester.ensureVisible(resetButton);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    expect(controller.value.getMaxScaleOnAxis(), 1);
    expect(controller.value.storage[12], 0);
    expect(controller.value.storage[13], 0);
  });

  testWidgets('GPS di luar batas denah tidak diplot sebagai titik kampus', (
    WidgetTester tester,
  ) async {
    final position = Position(
      longitude: 105.22975,
      latitude: -5.3500,
      timestamp: DateTime(2026, 11, 12),
      accuracy: 12,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 0,
    );
    await tester.pumpWidget(
      MaterialApp(home: MapPage(positionProvider: () async => position)),
    );

    final locationButton = find.byTooltip('Lokasi saya');
    await tester.ensureVisible(locationButton);
    await tester.tap(locationButton);
    await tester.pumpAndSettle();

    expect(find.text('GPS di luar denah'), findsOneWidget);
    expect(
      find.text('GPS aktif, tetapi lokasi berada di luar area denah kampus.'),
      findsOneWidget,
    );
  });

  testWidgets('GPS bergerak memperbarui marker dan mengikuti pengguna', (
    WidgetTester tester,
  ) async {
    final updates = StreamController<Position>.broadcast(sync: true);
    final firstPosition = Position(
      longitude: 105.22975,
      latitude: -5.3566,
      timestamp: DateTime(2026, 11, 12),
      accuracy: 8,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 0,
    );
    final movedPosition = Position(
      longitude: 105.23025,
      latitude: -5.3566,
      timestamp: DateTime(2026, 11, 12, 0, 0, 10),
      accuracy: 12,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 90,
      headingAccuracy: 1,
      speed: 1,
      speedAccuracy: 0,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapPage(
          positionProvider: () async => firstPosition,
          positionStreamProvider: () => updates.stream,
        ),
      ),
    );

    final locationButton = find.byTooltip('Lokasi saya');
    await tester.ensureVisible(locationButton);
    await tester.tap(locationButton);
    await tester.pumpAndSettle();
    final map = find.byType(InteractiveViewer);
    final controller = tester
        .widget<InteractiveViewer>(map)
        .transformationController!;
    final initialX = controller.value.storage[12];

    updates.add(movedPosition);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('GPS ±12 m · perkiraan'), findsOneWidget);
    expect(controller.value.storage[12], isNot(initialX));
    await tester.pumpWidget(const SizedBox());
    await updates.close();
  });

  testWidgets('GPS dengan akurasi buruk tidak digambar atau memusatkan peta', (
    WidgetTester tester,
  ) async {
    final inaccuratePosition = Position(
      longitude: 105.22975,
      latitude: -5.3566,
      timestamp: DateTime(2026, 11, 12),
      accuracy: 80,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 0,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapPage(positionProvider: () async => inaccuratePosition),
      ),
    );

    final locationButton = find.byTooltip('Lokasi saya');
    await tester.ensureVisible(locationButton);
    await tester.tap(locationButton);
    await tester.pumpAndSettle();

    expect(find.text('GPS ±80 m · akurasi rendah'), findsOneWidget);
    expect(find.text('GPS di luar denah'), findsNothing);
    expect(
      find.textContaining('Posisi tidak ditampilkan sebagai titik'),
      findsOneWidget,
    );
    final gpsStart = find.byKey(const ValueKey('route-use-gps-start'));
    await tester.ensureVisible(gpsStart);
    await tester.tap(gpsStart);
    await tester.pumpAndSettle();
    final findRoute = find.byKey(const ValueKey('find-campus-route'));
    await tester.ensureVisible(findRoute);
    await tester.tap(findRoute);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('terlalu rendah untuk menjadi titik awal rute'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('campus-route-distance')), findsNothing);

    final map = find.byType(InteractiveViewer);
    final controller = tester
        .widget<InteractiveViewer>(map)
        .transformationController!;
    expect(controller.value.storage[0], 1);
    expect(controller.value.storage[12], 0);
    expect(controller.value.storage[13], 0);
  });

  testWidgets('izin lokasi ditolak menampilkan pemberitahuan yang jelas', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MapPage(
          positionProvider: () async =>
              throw PermissionDeniedException('denied'),
        ),
      ),
    );

    final locationButton = find.byTooltip('Lokasi saya');
    await tester.ensureVisible(locationButton);
    await tester.tap(locationButton);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Izin lokasi tidak tersedia. Periksa izin aplikasi di pengaturan.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('GPS yang dinonaktifkan menampilkan pemberitahuan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MapPage(
          locationServiceStatusStreamProvider: () =>
              Stream<ServiceStatus>.value(ServiceStatus.disabled),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Layanan lokasi mati. Aktifkan GPS'),
      findsOneWidget,
    );
  });

  testWidgets('pencarian gedung menggeser peta dan menyorot hasil', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MapPage()));

    await tester.enterText(
      find.byKey(const ValueKey('map-location-search-field')),
      'Ki Hajar Dewantara',
    );
    await tester.pumpAndSettle();

    final result = find.byKey(
      const ValueKey(
        'map-search-result-location:Gedung Ki Hajar Dewantara (KHD)',
      ),
    );
    expect(result, findsOneWidget);
    await tester.tap(result);
    await tester.pumpAndSettle();

    final selectedLocation = find.byKey(
      const ValueKey('selected-map-location'),
    );
    expect(
      find.descendant(
        of: selectedLocation,
        matching: find.text('Gedung Ki Hajar Dewantara (KHD)'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: selectedLocation,
        matching: find.textContaining('Gedung Ki Hajar Dewantara.'),
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('map-location-search-field')),
      findsOneWidget,
    );

    final viewer = tester.widget<InteractiveViewer>(
      find.byType(InteractiveViewer),
    );
    expect(
      viewer.transformationController!.value.getMaxScaleOnAxis(),
      greaterThan(1),
    );
    expect(viewer.transformationController!.value.storage[12], isNot(0));
  });

  testWidgets(
    'pencarian ruangan menunjukkan lantai dan detail gedung terkait',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: MapPage()));

      await tester.enterText(
        find.byKey(const ValueKey('map-location-search-field')),
        'Pascasarjana',
      );
      await tester.pumpAndSettle();

      final result = find.byKey(
        const ValueKey(
          'map-search-result-room:Gedung Ki Hajar Dewantara (KHD):Lantai 5:Pascasarjana',
        ),
      );
      expect(result, findsOneWidget);
      await tester.tap(result);
      await tester.pumpAndSettle();

      expect(find.text('Pascasarjana'), findsOneWidget);
      expect(
        find.text('Gedung Ki Hajar Dewantara (KHD) · Lantai 5'),
        findsOneWidget,
      );
      expect(find.textContaining('Lantai 5 · Akademik'), findsOneWidget);
      expect(find.text('Detail Gedung'), findsNothing);
    },
  );

  testWidgets('pencarian fasilitas dan hasil yang tidak ditemukan', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MapPage()));
    final search = find.byKey(const ValueKey('map-location-search-field'));

    await tester.enterText(search, 'Masjid Albana');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('map-search-result-location:Masjid Albana')),
      findsOneWidget,
    );

    await tester.enterText(search, 'Lokasi yang tidak ada');
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Lokasi tidak ditemukan. Coba nama gedung, ruangan, atau fasilitas lain.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'rute kampus dapat dicari, dimulai, dilanjutkan, dan dibatalkan',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: MapPage()));

      final findRoute = find.byKey(const ValueKey('find-campus-route'));
      await tester.ensureVisible(findRoute);
      await tester.tap(findRoute);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('campus-route-distance')),
        findsOneWidget,
      );
      expect(find.textContaining('skala denah perkiraan'), findsOneWidget);

      final startNavigation = find.byKey(
        const ValueKey('start-campus-navigation'),
      );
      await tester.ensureVisible(startNavigation);
      await tester.tap(startNavigation);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('campus-route-current-step')),
        findsOneWidget,
      );
      final nextStep = find.text('Berikutnya');
      await tester.ensureVisible(nextStep);
      await tester.tap(nextStep);
      await tester.pumpAndSettle();
      expect(find.textContaining('Petunjuk 2 dari'), findsOneWidget);

      final cancel = find.byKey(const ValueKey('cancel-campus-navigation'));
      await tester.ensureVisible(cancel);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('campus-route-distance')), findsNothing);
    },
  );

  testWidgets('kategori, favorit, pencarian, dan profil dapat dinavigasi', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: MapPage()));

    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Pencarian'), findsOneWidget);
    expect(find.text('Favorit'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);

    final buildings = find.byKey(const ValueKey('map-category-Gedung'));
    await tester.tap(buildings);
    await tester.pumpAndSettle();
    expect(find.text('Gedung Kuliah Bersama (GKB)'), findsOneWidget);
    expect(find.text('Green House & Pembibitan'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('map-category-Semua')));
    await tester.pumpAndSettle();
    final favorite = find.byKey(const ValueKey('favorite-Perpustakaan'));
    await tester.ensureVisible(favorite);
    await tester.tap(favorite);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Favorit').last);
    await tester.pumpAndSettle();
    expect(find.text('Perpustakaan'), findsOneWidget);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Peta Digital Politeknik Negeri Lampung'), findsOneWidget);

    await tester.tap(find.text('Pencarian'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(
            find.byKey(const ValueKey('map-location-search-field')),
          )
          .focusNode!
          .hasFocus,
      isTrue,
    );
  });

  testWidgets('titik awal GPS dapat digunakan untuk mencari rute', (
    WidgetTester tester,
  ) async {
    final position = Position(
      longitude: 105.228134,
      latitude: -5.3529204,
      timestamp: DateTime(2026, 11, 12),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 1,
      heading: 0,
      headingAccuracy: 1,
      speed: 0,
      speedAccuracy: 0,
    );
    await tester.pumpWidget(
      MaterialApp(home: MapPage(positionProvider: () async => position)),
    );

    final useGps = find.byKey(const ValueKey('route-use-gps-start'));
    await tester.ensureVisible(useGps);
    await tester.tap(useGps);
    await tester.pumpAndSettle();
    expect(find.text('Lokasi GPS sebagai titik awal'), findsOneWidget);

    final findRoute = find.byKey(const ValueKey('find-campus-route'));
    await tester.ensureVisible(findRoute);
    await tester.tap(findRoute);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('campus-route-distance')), findsOneWidget);
  });
}
