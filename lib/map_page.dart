import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'campus_routing.dart';
import 'map_calibration.dart';

const Color _primaryColor = Color(0xFF087F5B);
const Color _pageColor = Color(0xFFF4F7F5);
const Size _mapCoordinates = Size(840, 904);
const double _mapInset = 36;

// Approximate georeferencing; replace with surveyed campus bounds when available.
const double _campusWestLongitude = 105.2260;
const double _campusEastLongitude = 105.2335;
const double _campusNorthLatitude = -5.3524;
const double _campusSouthLatitude = -5.3608;
const double _maximumReliableGpsAccuracyMeters = 25;

const CampusMapCalibration _campusMapCalibration = CampusMapCalibration(
  westLongitude: _campusWestLongitude,
  eastLongitude: _campusEastLongitude,
  northLatitude: _campusNorthLatitude,
  southLatitude: _campusSouthLatitude,
  mapSize: _mapCoordinates,
  mapInset: _mapInset,
);

typedef UserPositionProvider = Future<Position> Function();
typedef UserPositionStreamProvider = Stream<Position> Function();
typedef LocationServiceStatusStreamProvider = Stream<ServiceStatus> Function();

class _LocationUnavailable implements Exception {
  const _LocationUnavailable(this.message);

  final String message;
}

class _MapLocation {
  const _MapLocation({
    required this.name,
    required this.description,
    required this.icon,
    required this.position,
    this.markerPosition,
    this.rooms = const [],
    this.floors = const [],
  });

  final String name;
  final String description;
  final IconData icon;
  final Offset position;
  final Offset? markerPosition;
  final List<String> rooms;
  final List<_BuildingFloor> floors;

  Offset get mapMarkerPosition => markerPosition ?? position;
  bool get isBuilding => name.startsWith('Gedung') || name == 'Perpustakaan';

  List<_BuildingFloor> get roomFloors {
    if (floors.isNotEmpty) return floors;
    if (rooms.isEmpty) return const [];
    return [
      _BuildingFloor(
        name: isBuilding ? 'Lantai 1' : 'Fasilitas',
        category: 'Fasilitas',
        rooms: rooms,
      ),
    ];
  }
}

class _BuildingFloor {
  const _BuildingFloor({
    required this.name,
    required this.category,
    required this.rooms,
  });

  final String name;
  final String category;
  final List<String> rooms;
}

class _MapSearchResult {
  const _MapSearchResult({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.location,
    this.floor,
  });

  final String id;
  final String title;
  final String subtitle;
  final _MapLocation location;
  final _BuildingFloor? floor;

  bool get isRoom => floor != null;

  String get information => isRoom
      ? '${location.description}\n${floor!.name} · ${floor!.category}'
      : location.description;
}

const List<_MapLocation> _locations = [
  _MapLocation(
    name: 'Pos Satpam & Gerbang Belakang',
    description: 'Pintu belakang kampus dan pos keamanan.',
    icon: Icons.security_outlined,
    position: Offset(239, 45),
    rooms: ['Pos keamanan'],
  ),
  _MapLocation(
    name: 'Kawasan Peternakan',
    description: 'Area peternakan dan kandang terpadu Polinela.',
    icon: Icons.pets_outlined,
    position: Offset(358, 136),
    rooms: ['Kandang terpadu'],
  ),
  _MapLocation(
    name: 'Green House & Pembibitan',
    description: 'Kawasan rumah kaca dan pembibitan tanaman.',
    icon: Icons.yard_outlined,
    position: Offset(105, 173),
    rooms: ['Green house', 'Area pembibitan'],
  ),
  _MapLocation(
    name: 'Gedung Smart Food Security (SFS)',
    description: 'Gedung Smart Food Security dan fasilitas layanan terpadu.',
    icon: Icons.account_balance_outlined,
    position: Offset(145, 224),
    rooms: [
      'Gedung Seni (Gedung Terpadu)',
      'Gedung Unit Layanan Terpadu (ULT)',
    ],
  ),
  _MapLocation(
    name: 'Embung Polinela',
    description: 'Embung kampus Politeknik Negeri Lampung.',
    icon: Icons.water_outlined,
    position: Offset(323, 242),
  ),
  _MapLocation(
    name: 'Gedung Kuliah Bersama (GKB)',
    description: 'Gedung perkuliahan bersama.',
    icon: Icons.school_outlined,
    position: Offset(163, 322),
    rooms: ['Ruang kuliah'],
  ),
  _MapLocation(
    name: 'Gedung Ekbis',
    description: 'Gedung Jurusan Ekonomi dan Bisnis.',
    icon: Icons.business_center_outlined,
    position: Offset(400, 464),
    rooms: ['Ruang kuliah', 'Ruang dosen'],
  ),
  _MapLocation(
    name: 'Gedung Seroja',
    description: 'Gedung Seroja di area kampus bagian timur.',
    icon: Icons.apartment_outlined,
    position: Offset(450, 460),
  ),
  _MapLocation(
    name: 'Gedung Analisis',
    description: 'Gedung laboratorium analisis.',
    icon: Icons.science_outlined,
    position: Offset(510, 490),
    rooms: ['Laboratorium Analisis'],
  ),
  _MapLocation(
    name: 'Gedung Sakura',
    description: 'Gedung untuk kegiatan perkuliahan komputer.',
    icon: Icons.apartment_outlined,
    position: Offset(518, 535),
    markerPosition: Offset(518, 535),
    rooms: ['Ruang Perkuliahan Komputer'],
  ),
  _MapLocation(
    name: 'PPA',
    description: 'Area PPA pada simpang utama denah kampus.',
    icon: Icons.place_outlined,
    position: Offset(302, 545),
  ),
  _MapLocation(
    name: 'Gedung GSG',
    description: 'Gedung Serba Guna.',
    icon: Icons.account_balance_outlined,
    position: Offset(421, 580),
    rooms: ['Aula serbaguna'],
  ),
  _MapLocation(
    name: 'Gedung H',
    description: 'Gedung untuk kegiatan perkuliahan.',
    icon: Icons.apartment_outlined,
    position: Offset(530, 568),
    rooms: ['Ruang kuliah', 'Laboratorium'],
  ),
  _MapLocation(
    name: 'Gedung O',
    description: 'Gedung Jurusan Perikanan dan Kelautan.',
    icon: Icons.water_outlined,
    position: Offset(395, 645),
    rooms: ['Ruang kuliah', 'Laboratorium'],
  ),
  _MapLocation(
    name: 'Masjid Albana Lama',
    description: 'Masjid Albana lama di area kampus.',
    icon: Icons.mosque_outlined,
    position: Offset(500, 650),
  ),
  _MapLocation(
    name: 'Masjid Albana',
    description: 'Masjid kampus Politeknik Negeri Lampung.',
    icon: Icons.mosque_outlined,
    position: Offset(585, 675),
  ),
  _MapLocation(
    name: 'Gedung CB',
    description: 'Gedung CB di sisi timur kampus.',
    icon: Icons.apartment_outlined,
    position: Offset(544, 711),
  ),
  _MapLocation(
    name: 'Perpustakaan',
    description: 'Fasilitas membaca dan mencari referensi.',
    icon: Icons.local_library_outlined,
    position: Offset(478, 738),
    rooms: ['Ruang baca', 'Ruang referensi', 'Ruang diskusi'],
  ),
  _MapLocation(
    name: 'Gedung Administrasi',
    description: 'Gedung administrasi kampus.',
    icon: Icons.business_outlined,
    position: Offset(552, 738),
    rooms: ['Area Pelayanan Administrasi'],
  ),
  _MapLocation(
    name: 'Gedung Ki Hajar Dewantara (KHD)',
    description: 'Gedung Ki Hajar Dewantara.',
    icon: Icons.account_balance_outlined,
    position: Offset(638, 726),
    floors: [
      _BuildingFloor(
        name: 'Lantai 1',
        category: 'Administrasi',
        rooms: ['Bagian Kepegawaian', 'Area Pelayanan Administrasi'],
      ),
      _BuildingFloor(
        name: 'Lantai 2',
        category: 'Dosen',
        rooms: ['Ruangan Dosen'],
      ),
      _BuildingFloor(
        name: 'Lantai 3',
        category: 'Dosen',
        rooms: ['Ruangan Dosen'],
      ),
      _BuildingFloor(
        name: 'Lantai 4',
        category: 'Akademik',
        rooms: ['Ruang Perkuliahan', 'Ruang Kelas'],
      ),
      _BuildingFloor(
        name: 'Lantai 5',
        category: 'Akademik',
        rooms: ['Ruang Perkuliahan', 'Pascasarjana'],
      ),
    ],
  ),
  _MapLocation(
    name: 'Gerbang Depan & Pos Satpam',
    description: 'Pintu masuk utama kampus dan pos keamanan.',
    icon: Icons.door_front_door_outlined,
    position: Offset(592, 806),
    rooms: ['Pos keamanan'],
  ),
  _MapLocation(
    name: 'Gerbang Samping & Pos Satpam',
    description: 'Akses samping kampus dan pos keamanan.',
    icon: Icons.security_outlined,
    position: Offset(709, 687),
    markerPosition: Offset(725, 696),
    rooms: ['Pos keamanan'],
  ),
];

class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    this.positionProvider,
    this.positionStreamProvider,
    this.locationServiceStatusStreamProvider,
  });

  final UserPositionProvider? positionProvider;
  final UserPositionStreamProvider? positionStreamProvider;
  final LocationServiceStatusStreamProvider?
  locationServiceStatusStreamProvider;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> with SingleTickerProviderStateMixin {
  String? _selectedLocation;
  final TransformationController _mapController = TransformationController();
  final GlobalKey _mapViewportKey = GlobalKey();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  late final AnimationController _mapAnimationController;
  Animation<Matrix4>? _mapAnimation;
  CurvedAnimation? _mapCurve;
  final Map<int, Offset> _touchPointers = {};
  int? _tapPointer;
  Offset? _tapDownPosition;
  Offset? _lastPointerPosition;
  bool _tapMoved = false;
  double? _pinchStartDistance;
  double? _pinchStartScale;
  Offset? _pinchScenePoint;
  Position? _userPosition;
  Position? _lastRoutedGpsPosition;
  Offset? _userMapPosition;
  double _userAccuracyRadius = 0;
  StreamSubscription<Position>? _positionSubscription;
  StreamSubscription<ServiceStatus>? _serviceStatusSubscription;
  bool _isLocating = false;
  String _searchQuery = '';
  _MapSearchResult? _selectedSearchResult;
  String _routeStartName = _locations.first.name;
  String _routeDestinationName = 'Masjid Albana';
  bool _routeStartsFromGps = false;
  bool _isFindingRoute = false;
  bool _isNavigating = false;
  bool _isFollowingUser = false;
  int _activeTab = 0;
  String _selectedCategory = 'Semua';
  final Set<String> _favoriteLocations = {};
  CampusRoute? _route;
  int _currentRouteStep = 0;

  @override
  void initState() {
    super.initState();
    _mapAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..addListener(_updateMapAnimation);
    if (widget.locationServiceStatusStreamProvider != null) {
      _watchLocationServiceStatus();
    }
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _serviceStatusSubscription?.cancel();
    _mapCurve?.dispose();
    _mapAnimationController
      ..removeListener(_updateMapAnimation)
      ..dispose();
    _mapController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _updateMapAnimation() {
    final animation = _mapAnimation;
    if (animation != null) _mapController.value = animation.value;
  }

  List<_MapSearchResult> get _searchResults {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return const [];

    final results = <_MapSearchResult>[];
    for (final location in _locations) {
      if (location.name.toLowerCase().contains(query) ||
          location.description.toLowerCase().contains(query)) {
        results.add(
          _MapSearchResult(
            id: 'location:${location.name}',
            title: location.name,
            subtitle: location.description,
            location: location,
          ),
        );
      }

      for (final floor in location.roomFloors) {
        for (final room in floor.rooms) {
          if (room.toLowerCase().contains(query) ||
              floor.name.toLowerCase().contains(query) ||
              floor.category.toLowerCase().contains(query)) {
            results.add(
              _MapSearchResult(
                id: 'room:${location.name}:${floor.name}:$room',
                title: room,
                subtitle: '${location.name} · ${floor.name}',
                location: location,
                floor: floor,
              ),
            );
          }
        }
      }
    }
    return results;
  }

  void _stopMapAnimation() {
    if (_mapAnimationController.isAnimating) {
      _mapAnimationController.stop();
    }
  }

  void _zoomMap(double factor, Size mapSize) {
    _stopMapAnimation();
    final transform = _mapController.value.clone();
    final currentScale = transform.getMaxScaleOnAxis();
    final nextScale = (currentScale * factor).clamp(1.0, 3.0).toDouble();
    if (nextScale == currentScale) return;

    final scaleRatio = nextScale / currentScale;
    final centerX = mapSize.width / 2;
    final centerY = mapSize.height / 2;
    final translationX = transform.storage[12];
    final translationY = transform.storage[13];

    transform
      ..storage[0] = nextScale
      ..storage[5] = nextScale
      ..storage[10] = 1
      ..storage[12] = centerX - (centerX - translationX) * scaleRatio
      ..storage[13] = centerY - (centerY - translationY) * scaleRatio;
    _mapController.value = transform;
  }

  void _resetMap() {
    _stopMapAnimation();
    _mapController.value = Matrix4.identity();
  }

  void _selectSearchResult(_MapSearchResult result) {
    final mapSize = _mapViewportKey.currentContext?.size;
    if (mapSize == null) {
      _showLocationMessage('Peta belum siap. Coba pilih lokasi sekali lagi.');
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    _stopMapAnimation();
    setState(() {
      _selectedSearchResult = result;
      _selectedLocation = result.location.name;
      _searchQuery = '';
    });
    _searchController.clear();

    final markerPosition = result.location.mapMarkerPosition;
    final scale = _mapController.value
        .getMaxScaleOnAxis()
        .clamp(1.6, 2.4)
        .toDouble();
    final scenePosition = Offset(
      (markerPosition.dx + _mapInset) / _mapCoordinates.width * mapSize.width,
      (markerPosition.dy + _mapInset) / _mapCoordinates.height * mapSize.height,
    );
    final target = Matrix4.identity()
      ..storage[0] = scale
      ..storage[5] = scale
      ..storage[10] = 1
      ..storage[12] = mapSize.width / 2 - scenePosition.dx * scale
      ..storage[13] = mapSize.height / 2 - scenePosition.dy * scale;
    _mapCurve?.dispose();
    _mapCurve = CurvedAnimation(
      parent: _mapAnimationController,
      curve: Curves.easeInOutCubic,
    );
    _mapAnimation = Matrix4Tween(
      begin: _mapController.value.clone(),
      end: target,
    ).animate(_mapCurve!);
    _mapAnimationController.forward(from: 0);
  }

  Future<Position> _getCurrentPosition() async {
    final provider = widget.positionProvider;
    if (provider != null) return provider();

    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const _LocationUnavailable(
        'Layanan lokasi mati. Aktifkan GPS, lalu coba lagi.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const _LocationUnavailable(
        'Izin lokasi ditolak. Izinkan akses lokasi untuk menggunakan fitur ini.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const _LocationUnavailable(
        'Izin lokasi diblokir. Aktifkan izin lokasi PETA-PL melalui pengaturan aplikasi.',
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }

  Stream<Position> _getPositionStream() {
    final provider = widget.positionStreamProvider;
    if (provider != null) return provider();
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    );
  }

  void _watchLocationServiceStatus() {
    if (_serviceStatusSubscription != null) return;
    late final Stream<ServiceStatus> serviceStatusStream;
    try {
      serviceStatusStream =
          widget.locationServiceStatusStreamProvider?.call() ??
          Geolocator.getServiceStatusStream();
    } on Object catch (error) {
      _showLocationMessage('Status layanan GPS tidak dapat dipantau: $error');
      return;
    }
    _serviceStatusSubscription = serviceStatusStream.listen(
      (status) {
        if (status == ServiceStatus.disabled) {
          _stopPositionUpdates();
          if (!mounted) return;
          setState(() {
            _userPosition = null;
            _userMapPosition = null;
            _userAccuracyRadius = 0;
            _isFollowingUser = false;
            if (_routeStartsFromGps && (_isNavigating || _route != null)) {
              _route = null;
              _isNavigating = false;
              _lastRoutedGpsPosition = null;
            }
          });
          _showLocationMessage(
            'Layanan lokasi mati. Aktifkan GPS, lalu tekan Lokasi saya '
            'untuk mencoba kembali.',
          );
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (mounted) {
          _showLocationMessage(
            'Status layanan GPS tidak dapat dipantau: $error',
          );
        }
      },
    );
  }

  void _startPositionUpdates() {
    if (_positionSubscription != null) return;
    if (widget.positionProvider != null &&
        widget.positionStreamProvider == null) {
      return;
    }
    if (_serviceStatusSubscription == null && widget.positionProvider == null) {
      _watchLocationServiceStatus();
    }
    Stream<Position> stream;
    try {
      stream = _getPositionStream();
    } on Object catch (error) {
      _showLocationMessage('Pembaruan GPS tidak dapat dimulai: $error');
      return;
    }

    _positionSubscription = stream.listen(
      _updateUserPosition,
      onError: (Object error, StackTrace stackTrace) {
        _stopPositionUpdates();
        if (!mounted) return;
        setState(() {
          _userPosition = null;
          _userMapPosition = null;
          _userAccuracyRadius = 0;
          _isFollowingUser = false;
          if (_routeStartsFromGps && (_isNavigating || _route != null)) {
            _route = null;
            _isNavigating = false;
            _lastRoutedGpsPosition = null;
          }
        });
        _showLocationMessage(
          'Pembaruan GPS gagal. Periksa layanan dan izin lokasi, lalu '
          'tekan Lokasi saya untuk mencoba kembali. ($error)',
        );
      },
      onDone: () {
        _positionSubscription = null;
        if (!mounted) return;
        _showLocationMessage('Pembaruan GPS berhenti.');
      },
    );
  }

  void _stopPositionUpdates() {
    final subscription = _positionSubscription;
    _positionSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
  }

  Offset? _projectUserPosition(Position position) {
    return _campusMapCalibration.project(
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }

  double _accuracyRadiusInMapCoordinates(Position position) {
    return _campusMapCalibration.accuracyRadiusInMapUnits(
      latitude: position.latitude,
      accuracyMeters: position.accuracy,
    );
  }

  bool _hasReliableAccuracy(Position position) =>
      position.accuracy.isFinite &&
      position.accuracy >= 0 &&
      position.accuracy <= _maximumReliableGpsAccuracyMeters;

  void _centerMapOnUser(Offset mapPosition, Size mapSize) {
    _stopMapAnimation();
    final scale = _mapController.value
        .getMaxScaleOnAxis()
        .clamp(2.0, 3.0)
        .toDouble();
    final scenePosition = Offset(
      (mapPosition.dx + _mapInset) / _mapCoordinates.width * mapSize.width,
      (mapPosition.dy + _mapInset) / _mapCoordinates.height * mapSize.height,
    );
    final transform = Matrix4.identity()
      ..storage[0] = scale
      ..storage[5] = scale
      ..storage[10] = 1
      ..storage[12] = mapSize.width / 2 - scenePosition.dx * scale
      ..storage[13] = mapSize.height / 2 - scenePosition.dy * scale;
    _mapController.value = transform;
  }

  Future<void> _showUserLocation(Size mapSize) async {
    if (_isLocating) return;
    setState(() => _isLocating = true);

    try {
      final position = await _getCurrentPosition();
      if (!mounted) return;
      _updateUserPosition(position);
      _isFollowingUser = true;
      _startPositionUpdates();
      final mapPosition = _userMapPosition;
      if (!_hasReliableAccuracy(position)) {
        _showLocationMessage(
          'Akurasi GPS ±${position.accuracy.round()} m terlalu rendah. '
          'Posisi tidak ditampilkan sebagai titik dan tidak digunakan untuk '
          'navigasi. Coba lagi di area dengan sinyal lebih baik.',
        );
      } else if (mapPosition == null) {
        _showLocationMessage(
          'GPS aktif, tetapi lokasi berada di luar area denah kampus.',
        );
      } else {
        _centerMapOnUser(mapPosition, mapSize);
        _showLocationMessage(
          'Lokasi ditemukan (akurasi ±${position.accuracy.round()} m). '
          'Posisi GPS diperbarui otomatis. Posisi di denah bersifat '
          'perkiraan; kalibrasi belum disurvei.',
        );
      }
    } on _LocationUnavailable catch (error) {
      _showLocationMessage(error.message);
    } on LocationServiceDisabledException {
      _showLocationMessage(
        'Layanan lokasi mati. Aktifkan GPS, lalu coba lagi.',
      );
    } on PermissionDeniedException {
      _showLocationMessage(
        'Izin lokasi tidak tersedia. Periksa izin aplikasi di pengaturan.',
      );
    } on TimeoutException {
      _showLocationMessage(
        'Waktu pencarian lokasi habis. Coba lagi di area dengan sinyal GPS lebih baik.',
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _updateUserPosition(Position position) {
    if (!mounted) return;
    final mapPosition = _hasReliableAccuracy(position)
        ? _projectUserPosition(position)
        : null;
    setState(() {
      _userPosition = position;
      _userMapPosition = mapPosition;
      _userAccuracyRadius = _accuracyRadiusInMapCoordinates(position);
    });
    if (_isFollowingUser && mapPosition != null) {
      final mapSize = _mapViewportKey.currentContext?.size;
      if (mapSize != null) _centerMapOnUser(mapPosition, mapSize);
    }

    if (!_routeStartsFromGps || (!_isNavigating && _route == null)) return;
    if (mapPosition == null) {
      setState(() {
        _route = null;
        _isNavigating = false;
        _lastRoutedGpsPosition = null;
      });
      _showLocationMessage(
        !_hasReliableAccuracy(position)
            ? 'Akurasi GPS memburuk; navigasi dihentikan agar posisi tidak '
                  'dianggap tepat.'
            : 'Lokasi GPS berada di luar denah; navigasi dihentikan.',
      );
      return;
    }

    final lastRoutedPosition = _lastRoutedGpsPosition;
    if (lastRoutedPosition != null &&
        Geolocator.distanceBetween(
              lastRoutedPosition.latitude,
              lastRoutedPosition.longitude,
              position.latitude,
              position.longitude,
            ) <
            15) {
      return;
    }

    final destination = _locations.firstWhere(
      (item) => item.name == _routeDestinationName,
    );
    final updatedRoute = CampusRoadNetwork.findRoute(
      start: mapPosition,
      startName: 'lokasi GPS',
      destination: destination.position,
      destinationName: destination.name,
    );
    if (updatedRoute == null) {
      setState(() {
        _route = null;
        _isNavigating = false;
        _lastRoutedGpsPosition = null;
      });
      _showLocationMessage(
        'Rute GPS tidak lagi terhubung ke jalan kampus; navigasi dihentikan.',
      );
      return;
    }
    setState(() {
      _route = updatedRoute;
      _currentRouteStep = math.min(
        _currentRouteStep,
        updatedRoute.steps.length - 1,
      );
      _lastRoutedGpsPosition = position;
    });
  }

  void _showLocationMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _findCampusRoute() async {
    if (_isFindingRoute) return;
    setState(() {
      _isFindingRoute = true;
      _route = null;
      _isNavigating = false;
    });

    try {
      Offset start;
      String startName;
      Position? gpsStartPosition;
      if (_routeStartsFromGps) {
        final position = await _getCurrentPosition();
        if (!mounted) return;
        if (!_hasReliableAccuracy(position)) {
          _updateUserPosition(position);
          _showLocationMessage(
            'Akurasi GPS ±${position.accuracy.round()} m terlalu rendah '
            'untuk menjadi titik awal rute.',
          );
          return;
        }
        final mapPosition = _projectUserPosition(position);
        if (mapPosition == null) {
          _updateUserPosition(position);
          _showLocationMessage(
            'Lokasi GPS berada di luar area denah kampus dan tidak dapat '
            'digunakan sebagai titik awal.',
          );
          return;
        }
        _updateUserPosition(position);
        _isFollowingUser = true;
        _startPositionUpdates();
        gpsStartPosition = position;
        start = mapPosition;
        startName = 'lokasi GPS';
      } else {
        final location = _locations.firstWhere(
          (item) => item.name == _routeStartName,
        );
        start = location.position;
        startName = location.name;
      }

      final destination = _locations.firstWhere(
        (item) => item.name == _routeDestinationName,
      );
      final route = CampusRoadNetwork.findRoute(
        start: start,
        startName: startName,
        destination: destination.position,
        destinationName: destination.name,
      );
      if (!mounted) return;
      if (route == null) {
        _showLocationMessage(
          'Rute tidak tersedia: lokasi mungkin terlalu jauh dari jalan '
          'tergambar atau tidak terhubung dengan jaringan jalan kampus.',
        );
        return;
      }

      setState(() {
        _route = route;
        _currentRouteStep = 0;
        _lastRoutedGpsPosition = gpsStartPosition;
        _selectedLocation = destination.name;
      });
      _centerMapOnRoute(route);
    } on _LocationUnavailable catch (error) {
      _showLocationMessage(error.message);
    } on LocationServiceDisabledException {
      _showLocationMessage(
        'Layanan lokasi mati. Aktifkan GPS, lalu coba lagi.',
      );
    } on PermissionDeniedException {
      _showLocationMessage(
        'Izin lokasi tidak tersedia. Periksa izin aplikasi di pengaturan.',
      );
    } on TimeoutException {
      _showLocationMessage(
        'Waktu pencarian lokasi habis. Coba lagi di area dengan sinyal GPS lebih baik.',
      );
    } finally {
      if (mounted) setState(() => _isFindingRoute = false);
    }
  }

  void _centerMapOnRoute(CampusRoute route) {
    final mapSize = _mapViewportKey.currentContext?.size;
    if (mapSize == null || route.points.isEmpty) return;

    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final point in route.points) {
      minX = math.min(minX, point.dx);
      minY = math.min(minY, point.dy);
      maxX = math.max(maxX, point.dx);
      maxY = math.max(maxY, point.dy);
    }
    final routeWidth = math.max(1, maxX - minX);
    final routeHeight = math.max(1, maxY - minY);
    final scale = math
        .min(
          mapSize.width * 0.86 / routeWidth,
          mapSize.height * 0.86 / routeHeight,
        )
        .clamp(1.0, 2.2)
        .toDouble();
    final center = Offset(
      (minX + maxX) / 2,
      (minY + maxY) / 2,
    );
    final sceneCenter = Offset(
      (center.dx + _mapInset) / _mapCoordinates.width * mapSize.width,
      (center.dy + _mapInset) / _mapCoordinates.height * mapSize.height,
    );
    final target = Matrix4.identity()
      ..storage[0] = scale
      ..storage[5] = scale
      ..storage[10] = 1
      ..storage[12] = mapSize.width / 2 - sceneCenter.dx * scale
      ..storage[13] = mapSize.height / 2 - sceneCenter.dy * scale;
    _stopMapAnimation();
    _mapCurve?.dispose();
    _mapCurve = CurvedAnimation(
      parent: _mapAnimationController,
      curve: Curves.easeInOutCubic,
    );
    _mapAnimation = Matrix4Tween(
      begin: _mapController.value.clone(),
      end: target,
    ).animate(_mapCurve!);
    _mapAnimationController.forward(from: 0);
  }

  void _cancelCampusRoute() {
    setState(() {
      _route = null;
      _isNavigating = false;
      _currentRouteStep = 0;
      _lastRoutedGpsPosition = null;
      _selectedLocation = null;
    });
  }

  List<_MapLocation> get _visibleLocations {
    final locations = _activeTab == 2
        ? _locations
              .where((location) => _favoriteLocations.contains(location.name))
              .toList()
        : _locations;
    return switch (_selectedCategory) {
      'Gedung' => locations.where((location) => location.isBuilding).toList(),
      'Fasilitas' =>
        locations
            .where(
              (location) =>
                  !location.isBuilding &&
                  !location.name.startsWith('Gerbang') &&
                  !location.name.startsWith('Pos Satpam'),
            )
            .toList(),
      'Gerbang' =>
        locations
            .where(
              (location) =>
                  location.name.startsWith('Gerbang') ||
                  location.name.startsWith('Pos Satpam'),
            )
            .toList(),
      _ => locations,
    };
  }

  void _selectBottomTab(int index) {
    setState(() => _activeTab = index);
    if (index == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocusNode.requestFocus();
      });
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  void _toggleFavorite(_MapLocation location) {
    setState(() {
      if (!_favoriteLocations.add(location.name)) {
        _favoriteLocations.remove(location.name);
      }
    });
  }

  Widget _buildCategorySelector() {
    const categories = ['Semua', 'Gedung', 'Fasilitas', 'Gerbang'];
    return SizedBox(
      height: 42,
      child: ListView.separated(
        key: const ValueKey('map-category-selector'),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final category = categories[index];
          final selected = category == _selectedCategory;
          final icon = switch (category) {
            'Gedung' => Icons.apartment_outlined,
            'Fasilitas' => Icons.park_outlined,
            'Gerbang' => Icons.door_front_door_outlined,
            _ => Icons.grid_view_rounded,
          };
          return ChoiceChip(
            key: ValueKey('map-category-$category'),
            selected: selected,
            showCheckmark: false,
            avatar: Icon(
              icon,
              size: 17,
              color: selected ? Colors.white : _primaryColor,
            ),
            label: Text(category),
            labelStyle: TextStyle(
              color: selected ? Colors.white : const Color(0xFF34463D),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            selectedColor: _primaryColor,
            backgroundColor: Colors.white,
            side: BorderSide(
              color: selected ? _primaryColor : const Color(0xFFE2EAE5),
            ),
            onSelected: (_) => setState(() => _selectedCategory = category),
          );
        },
      ),
    );
  }

  Widget _buildFavoritePage() {
    final favorites = _locations
        .where((location) => _favoriteLocations.contains(location.name))
        .toList();
    return SafeArea(
      child: CustomScrollView(
        key: const ValueKey('favorites-page'),
        slivers: [
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text(
                'Favorit',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          if (favorites.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.bookmark_border_rounded,
                        color: _primaryColor,
                        size: 42,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Belum ada lokasi favorit',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 5),
                      Text(
                        'Simpan lokasi dengan ikon bintang di daftar tempat.',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: favorites.length,
                itemBuilder: (context, index) =>
                    _buildLocationTile(favorites[index]),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildProfilePage() {
    return SafeArea(
      child: ListView(
        key: const ValueKey('profile-page'),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Profil',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 27,
                    backgroundColor: Color(0xFFE7F3EE),
                    child: Icon(
                      Icons.account_balance_outlined,
                      color: _primaryColor,
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PETA-PL',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Peta Digital Politeknik Negeri Lampung',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Card(
            color: Colors.white,
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: _primaryColor),
              title: const Text('Tentang aplikasi'),
              subtitle: const Text('PETA-PL · versi 1.0.0'),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: 'PETA-PL',
                applicationVersion: '1.0.0',
                children: const [
                  Text(
                    'Peta Digital Polinela membantu menemukan lokasi gedung, '
                    'fasilitas, dan ruangan di kampus.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationTile(_MapLocation location) {
    final isFavorite = _favoriteLocations.contains(location.name);
    return Card(
      key: ValueKey('map-location-tile-${location.name}'),
      margin: const EdgeInsets.only(bottom: 8),
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: const BorderSide(color: Color(0xFFE9EEEB)),
      ),
      child: ListTile(
        onTap: () => _showLocation(location),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE7F3EE),
          child: Icon(location.icon, color: _primaryColor, size: 20),
        ),
        title: Text(
          location.name,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          location.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          key: ValueKey('favorite-${location.name}'),
          tooltip: isFavorite ? 'Hapus dari favorit' : 'Simpan ke favorit',
          onPressed: () => _toggleFavorite(location),
          icon: Icon(
            isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
            color: isFavorite ? const Color(0xFFE5A322) : Colors.black45,
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedLocationCard(_MapLocation location) {
    final isFavorite = _favoriteLocations.contains(location.name);
    return Card(
      key: const ValueKey('map-selected-location-card'),
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFE7F3EE),
              child: Icon(location.icon, color: _primaryColor),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    location.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    location.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: isFavorite ? 'Hapus dari favorit' : 'Simpan ke favorit',
              onPressed: () => _toggleFavorite(location),
              icon: Icon(
                isFavorite ? Icons.star_rounded : Icons.star_outline_rounded,
                color: isFavorite ? const Color(0xFFE5A322) : Colors.black45,
              ),
            ),
            IconButton(
              tooltip: 'Detail lokasi',
              onPressed: () => _showLocation(location),
              icon: const Icon(Icons.arrow_forward_ios, size: 17),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavigationPanel() {
    final route = _route!;
    final stepIndex = _currentRouteStep.clamp(0, route.steps.length - 1);
    final step = route.steps[stepIndex];
    return Material(
      color: Colors.white,
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        child: Row(
          children: [
            const Icon(Icons.navigation_rounded, color: _primaryColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '~${route.distance.round()} m · jalan kaki',
                    style: const TextStyle(
                      color: _primaryColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    stepIndex == route.steps.length - 1
                        ? 'Tiba di tujuan'
                        : step.instruction,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            IconButton(
              key: const ValueKey('bottom-navigation-next-step'),
              tooltip: 'Petunjuk berikutnya',
              onPressed: stepIndex == route.steps.length - 1
                  ? null
                  : () => setState(() => _currentRouteStep++),
              icon: const Icon(Icons.arrow_forward_rounded),
            ),
            IconButton(
              key: const ValueKey('bottom-navigation-cancel'),
              tooltip: 'Batalkan navigasi',
              onPressed: _cancelCampusRoute,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }

  void _showLocation(_MapLocation location) {
    setState(() => _selectedLocation = location.name);
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => _LocationDetails(location: location),
      ),
    );
  }

  void _handleMapTap(Offset localPosition, Size size) {
    final mapPosition = Offset(
      localPosition.dx / size.width * _mapCoordinates.width - _mapInset,
      localPosition.dy / size.height * _mapCoordinates.height - _mapInset,
    );
    _MapLocation? closest;
    var closestDistance = double.infinity;
    for (final location in _locations) {
      final distance = (location.mapMarkerPosition - mapPosition).distance;
      if (distance < closestDistance) {
        closest = location;
        closestDistance = distance;
      }
    }

    if (closest != null && closestDistance < 54) {
      _showLocation(closest);
    }
  }

  void _handleMapPointerDown(PointerDownEvent event) {
    _stopMapAnimation();
    if (event.kind == PointerDeviceKind.mouse) {
      if ((event.buttons & kPrimaryMouseButton) == 0) return;
      _tapPointer = event.pointer;
      _tapDownPosition = event.localPosition;
      _lastPointerPosition = event.localPosition;
      _tapMoved = false;
      return;
    }

    if (event.kind != PointerDeviceKind.touch &&
        event.kind != PointerDeviceKind.stylus) {
      return;
    }

    _touchPointers[event.pointer] = event.localPosition;
    if (_touchPointers.length == 1) {
      _tapPointer = event.pointer;
      _tapDownPosition = event.localPosition;
      _lastPointerPosition = event.localPosition;
      _tapMoved = false;
    } else if (_touchPointers.length == 2) {
      _isFollowingUser = false;
      _tapPointer = null;
      _tapDownPosition = null;
      _lastPointerPosition = null;
      _tapMoved = true;
      _startPinch();
    }
  }

  void _handleMapPointerMove(PointerMoveEvent event) {
    if (_touchPointers.containsKey(event.pointer)) {
      _touchPointers[event.pointer] = event.localPosition;
      if (_touchPointers.length >= 2) {
        _updatePinch();
        return;
      }
    }

    if (event.pointer != _tapPointer ||
        _tapDownPosition == null ||
        _lastPointerPosition == null) {
      return;
    }

    final delta = event.localPosition - _lastPointerPosition!;
    final movement = event.localPosition - _tapDownPosition!;
    _lastPointerPosition = event.localPosition;
    if (!_tapMoved && movement.distance > kTouchSlop) {
      _tapMoved = true;
      _isFollowingUser = false;
      _applyMapPan(movement);
    } else if (_tapMoved) {
      _applyMapPan(delta);
    }
  }

  void _startPinch() {
    final points = _touchPointers.values.take(2).toList();
    if (points.length < 2) return;

    _pinchStartDistance = (points[0] - points[1]).distance;
    _pinchStartScale = _mapController.value.getMaxScaleOnAxis();
    final focalPoint = (points[0] + points[1]) / 2;
    final inverseTransform = _mapController.value.clone()..invert();
    _pinchScenePoint = MatrixUtils.transformPoint(inverseTransform, focalPoint);
  }

  void _updatePinch() {
    final startDistance = _pinchStartDistance;
    final startScale = _pinchStartScale;
    final scenePoint = _pinchScenePoint;
    if (startDistance == null ||
        startDistance == 0 ||
        startScale == null ||
        scenePoint == null) {
      return;
    }

    final points = _touchPointers.values.take(2).toList();
    if (points.length < 2) return;
    final focalPoint = (points[0] + points[1]) / 2;
    final distance = (points[0] - points[1]).distance;
    final scale = (startScale * distance / startDistance)
        .clamp(1.0, 3.0)
        .toDouble();
    final transform = _mapController.value.clone()
      ..storage[0] = scale
      ..storage[5] = scale
      ..storage[10] = 1
      ..storage[12] = focalPoint.dx - scenePoint.dx * scale
      ..storage[13] = focalPoint.dy - scenePoint.dy * scale;
    _mapController.value = transform;
  }

  void _applyMapPan(Offset delta) {
    final transform = _mapController.value.clone();
    transform
      ..storage[12] += delta.dx
      ..storage[13] += delta.dy;
    _mapController.value = transform;
  }

  void _handleMapPointerUp(PointerEvent event, Size mapSize) {
    if (event.kind == PointerDeviceKind.touch ||
        event.kind == PointerDeviceKind.stylus) {
      _touchPointers.remove(event.pointer);
      if (_pinchStartDistance != null) {
        _pinchStartDistance = null;
        _pinchStartScale = null;
        _pinchScenePoint = null;
        if (_touchPointers.length >= 2) {
          _startPinch();
        } else if (_touchPointers.length == 1) {
          final remainingPointer = _touchPointers.keys.first;
          final position = _touchPointers.values.first;
          _tapPointer = remainingPointer;
          _tapDownPosition = position;
          _lastPointerPosition = position;
          _tapMoved = true;
        }
      }
    }

    if (event.pointer == _tapPointer) {
      if (!_tapMoved && _tapDownPosition != null) {
        final inverseTransform = _mapController.value.clone()..invert();
        final mapPosition = MatrixUtils.transformPoint(
          inverseTransform,
          _tapDownPosition!,
        );
        _handleMapTap(mapPosition, mapSize);
      }
      _resetMapTap();
    }

    if (_touchPointers.isEmpty) {
      _pinchStartDistance = null;
      _pinchStartScale = null;
      _pinchScenePoint = null;
      _resetMapTap();
    }
  }

  void _handleMapPointerCancel(PointerCancelEvent event) {
    _touchPointers.remove(event.pointer);
    _pinchStartDistance = null;
    _pinchStartScale = null;
    _pinchScenePoint = null;
    if (event.pointer == _tapPointer || _touchPointers.isEmpty) {
      _resetMapTap();
    } else if (_touchPointers.length == 2) {
      _startPinch();
    }
  }

  void _resetMapTap() {
    _tapPointer = null;
    _tapDownPosition = null;
    _lastPointerPosition = null;
    _tapMoved = false;
  }

  Widget _buildRoutePlanner() {
    final route = _route;
    return Card(
      key: const ValueKey('campus-route-planner'),
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE2EAE5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.directions_walk, color: _primaryColor),
                SizedBox(width: 8),
                Text(
                  'Rute jalan kaki',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_routeStartsFromGps)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4F7F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.my_location,
                      color: Color(0xFF2878E5),
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        'Lokasi GPS sebagai titik awal',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('route-use-manual-start'),
                      onPressed: () => setState(() {
                        _routeStartsFromGps = false;
                        _route = null;
                        _isNavigating = false;
                        _lastRoutedGpsPosition = null;
                      }),
                      child: const Text('Ubah'),
                    ),
                  ],
                ),
              )
            else
              DropdownButtonFormField<String>(
                key: const ValueKey('route-start-picker'),
                initialValue: _routeStartName,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Lokasi awal',
                  prefixIcon: const Icon(Icons.trip_origin),
                  filled: true,
                  fillColor: const Color(0xFFF9FBF9),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: [
                  for (final location in _locations)
                    DropdownMenuItem(
                      value: location.name,
                      child: Text(
                        location.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _routeStartName = value;
                    _route = null;
                    _isNavigating = false;
                    _lastRoutedGpsPosition = null;
                  });
                },
              ),
            if (!_routeStartsFromGps)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('route-use-gps-start'),
                  onPressed: _isFindingRoute
                      ? null
                      : () => setState(() {
                          _routeStartsFromGps = true;
                          _route = null;
                          _isNavigating = false;
                          _lastRoutedGpsPosition = null;
                        }),
                  icon: const Icon(Icons.my_location, size: 17),
                  label: const Text('Gunakan lokasi GPS sebagai titik awal'),
                ),
              ),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              key: const ValueKey('route-destination-picker'),
              initialValue: _routeDestinationName,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Lokasi tujuan',
                prefixIcon: const Icon(Icons.location_on_outlined),
                filled: true,
                fillColor: const Color(0xFFF9FBF9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              items: [
                for (final location in _locations)
                  DropdownMenuItem(
                    value: location.name,
                    child: Text(location.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _routeDestinationName = value;
                  _route = null;
                  _isNavigating = false;
                  _lastRoutedGpsPosition = null;
                });
              },
            ),
            const SizedBox(height: 10),
            if (route == null)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('find-campus-route'),
                  onPressed: _isFindingRoute ? null : _findCampusRoute,
                  icon: _isFindingRoute
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.alt_route),
                  label: Text(
                    _isFindingRoute ? 'Mencari rute...' : 'Cari rute',
                  ),
                ),
              )
            else ...[
              const Divider(height: 20),
              Row(
                children: [
                  const Icon(Icons.straighten, color: _primaryColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jarak perkiraan: ~${route.distance.round()} m',
                      key: const ValueKey('campus-route-distance'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Text(
                    'Jalan kaki',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Rute mengikuti jalan yang tergambar. Titik awal dan akhir '
                'berada di akses jalan terdekat; akses jalan kaki dari/ke '
                'bangunan atau GPS belum dipetakan. Jarak memakai skala denah '
                'perkiraan; estimasi waktu belum tersedia.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              if (_isNavigating) ...[
                const SizedBox(height: 12),
                _buildRouteStepCard(route),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('cancel-campus-navigation'),
                    onPressed: _cancelCampusRoute,
                    icon: const Icon(Icons.close),
                    label: const Text('Batalkan navigasi'),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        key: const ValueKey('start-campus-navigation'),
                        onPressed: () => setState(() {
                          _isNavigating = true;
                          _currentRouteStep = 0;
                        }),
                        icon: const Icon(Icons.navigation),
                        label: const Text('Mulai navigasi'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      key: const ValueKey('clear-campus-route'),
                      tooltip: 'Hapus rute',
                      onPressed: _cancelCampusRoute,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRouteStepCard(CampusRoute route) {
    final stepIndex = _currentRouteStep.clamp(0, route.steps.length - 1);
    final step = route.steps[stepIndex];
    final isLastStep = stepIndex == route.steps.length - 1;
    return Container(
      key: const ValueKey('campus-route-current-step'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3EE),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Petunjuk ${stepIndex + 1} dari ${route.steps.length}',
            style: const TextStyle(
              color: _primaryColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isLastStep ? 'Tiba di tujuan' : step.instruction,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (step.distance > 0) ...[
            const SizedBox(height: 3),
            Text(
              '~${step.distance.round()} m · perkiraan',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                onPressed: stepIndex == 0
                    ? null
                    : () => setState(() => _currentRouteStep--),
                icon: const Icon(Icons.arrow_back, size: 17),
                label: const Text('Sebelumnya'),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: isLastStep
                    ? null
                    : () => setState(() => _currentRouteStep++),
                icon: Icon(
                  isLastStep ? Icons.check : Icons.arrow_forward,
                  size: 17,
                ),
                label: Text(isLastStep ? 'Tujuan tercapai' : 'Berikutnya'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageColor,
      body: _activeTab == 2
          ? _buildFavoritePage()
          : _activeTab == 3
          ? _buildProfilePage()
          : SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: _primaryColor,
                                borderRadius: BorderRadius.circular(11),
                              ),
                              child: const Icon(
                                Icons.explore_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'PETA-PL',
                                    style: TextStyle(
                                      color: _primaryColor,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Politeknik Negeri Lampung',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Profil dan tentang aplikasi',
                              onPressed: () => _selectBottomTab(3),
                              icon: const Icon(Icons.account_circle_outlined),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          key: const ValueKey('map-location-search-field'),
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          onChanged: (value) => setState(() {
                            _searchQuery = value;
                            _selectedSearchResult = null;
                          }),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Cari gedung, ruangan, atau fasilitas...',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 13,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                            suffixIcon: _searchQuery.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Hapus pencarian peta',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {
                                        _searchQuery = '';
                                        _selectedSearchResult = null;
                                      });
                                    },
                                    icon: const Icon(Icons.close),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        _buildCategorySelector(),
                        if (_searchQuery.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _MapSearchSuggestions(
                            results: _searchResults,
                            onSelect: _selectSearchResult,
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Denah Kampus Polinela',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              'Kampus',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth * 0.96;
                            final mapSize = Size(
                              width,
                              width *
                                  _mapCoordinates.height /
                                  _mapCoordinates.width,
                            );
                            return Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: SizedBox(
                                  key: _mapViewportKey,
                                  width: width,
                                  height: mapSize.height,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: Listener(
                                          behavior: HitTestBehavior.opaque,
                                          onPointerDown: _handleMapPointerDown,
                                          onPointerMove: _handleMapPointerMove,
                                          onPointerUp: (event) =>
                                              _handleMapPointerUp(
                                                event,
                                                mapSize,
                                              ),
                                          onPointerCancel:
                                              _handleMapPointerCancel,
                                          child: InteractiveViewer(
                                            transformationController:
                                                _mapController,
                                            minScale: 1,
                                            maxScale: 3,
                                            panEnabled: false,
                                            scaleEnabled: false,
                                            boundaryMargin:
                                                const EdgeInsets.all(
                                                  double.infinity,
                                                ),
                                            child: CustomPaint(
                                              size: mapSize,
                                              painter: _CampusMapPainter(
                                                selectedLocation:
                                                    _selectedLocation,
                                                userPosition: _userMapPosition,
                                                userAccuracyRadius:
                                                    _userAccuracyRadius,
                                                route: _route,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      if (_userPosition != null)
                                        Positioned(
                                          left: 12,
                                          top: 12,
                                          child: Material(
                                            color: Colors.white,
                                            elevation: 2,
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 7,
                                                  ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    Icons.my_location,
                                                    color: Color(0xFF2878E5),
                                                    size: 15,
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Text(
                                                    !_hasReliableAccuracy(
                                                          _userPosition!,
                                                        )
                                                        ? 'GPS ±${_userPosition!.accuracy.round()} m · akurasi rendah'
                                                        : _userMapPosition ==
                                                              null
                                                        ? 'GPS di luar denah'
                                                        : 'GPS ±${_userPosition!.accuracy.round()} m · perkiraan',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      Positioned(
                                        right: 12,
                                        bottom: 12,
                                        child: Material(
                                          color: Colors.white,
                                          elevation: 3,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                tooltip: 'Lokasi saya',
                                                onPressed: _isLocating
                                                    ? null
                                                    : () => _showUserLocation(
                                                        mapSize,
                                                      ),
                                                icon: _isLocating
                                                    ? const SizedBox(
                                                        width: 18,
                                                        height: 18,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                            ),
                                                      )
                                                    : const Icon(
                                                        Icons.my_location,
                                                      ),
                                              ),
                                              const Divider(height: 1),
                                              IconButton(
                                                tooltip:
                                                    'Atur ulang tampilan peta',
                                                onPressed: _resetMap,
                                                icon: const Icon(
                                                  Icons.center_focus_strong,
                                                ),
                                              ),
                                              const Divider(height: 1),
                                              IconButton(
                                                tooltip: 'Perbesar peta',
                                                onPressed: () =>
                                                    _zoomMap(1.25, mapSize),
                                                icon: const Icon(Icons.add),
                                              ),
                                              const Divider(height: 1),
                                              IconButton(
                                                tooltip: 'Perkecil peta',
                                                onPressed: () =>
                                                    _zoomMap(0.8, mapSize),
                                                icon: const Icon(Icons.remove),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        if (_selectedSearchResult case final result?) ...[
                          const SizedBox(height: 10),
                          _SelectedSearchLocation(
                            result: result,
                            onOpenDetails: () => _showLocation(result.location),
                            onDismiss: () => setState(() {
                              _selectedSearchResult = null;
                              _selectedLocation = null;
                            }),
                          ),
                        ] else if (_selectedLocation
                            case final selectedName?) ...[
                          if (_locations.any(
                            (location) => location.name == selectedName,
                          )) ...[
                            const SizedBox(height: 10),
                            _buildSelectedLocationCard(
                              _locations.firstWhere(
                                (location) => location.name == selectedName,
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 10),
                        _buildRoutePlanner(),
                        const SizedBox(height: 12),
                        const Row(
                          children: [
                            Icon(
                              Icons.pan_tool_alt_outlined,
                              size: 16,
                              color: _primaryColor,
                            ),
                            SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Ketuk marker untuk detail, seret untuk menggeser, '
                                'dan gunakan tombol +/- atau cubit untuk zoom.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_userPosition != null) ...[
                          const SizedBox(height: 7),
                          const Text(
                            'Kalibrasi memakai batas geografis perkiraan. Posisi GPS '
                            'hanya ditampilkan sebagai titik jika akurasi perangkat '
                            '±25 m atau lebih baik; GPS yang lebih tidak pasti tidak '
                            'digambar dan tidak dapat menjadi titik awal rute.',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Lokasi kampus',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Text(
                              '${_visibleLocations.length} tempat',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ..._visibleLocations.map(_buildLocationTile),
                      ],
                    ),
                  ),
                ),
              ),
            ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isNavigating && _route != null) _buildBottomNavigationPanel(),
            NavigationBar(
              key: const ValueKey('peta-bottom-navigation'),
              selectedIndex: _activeTab,
              onDestinationSelected: _selectBottomTab,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              indicatorColor: const Color(0xFFE2F1E9),
              height: 66,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.map_outlined),
                  selectedIcon: Icon(Icons.map_rounded),
                  label: 'Beranda',
                ),
                NavigationDestination(
                  icon: Icon(Icons.search_rounded),
                  label: 'Pencarian',
                ),
                NavigationDestination(
                  icon: Icon(Icons.star_outline_rounded),
                  selectedIcon: Icon(Icons.star_rounded),
                  label: 'Favorit',
                ),
                NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded),
                  selectedIcon: Icon(Icons.person_rounded),
                  label: 'Profil',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MapSearchSuggestions extends StatelessWidget {
  const _MapSearchSuggestions({required this.results, required this.onSelect});

  final List<_MapSearchResult> results;
  final ValueChanged<_MapSearchResult> onSelect;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      child: results.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.search_off, color: Colors.black54),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Lokasi tidak ditemukan. Coba nama gedung, ruangan, atau fasilitas lain.',
                    ),
                  ),
                ],
              ),
            )
          : ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: results.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 56),
                itemBuilder: (context, index) {
                  final result = results[index];
                  return ListTile(
                    key: ValueKey('map-search-result-${result.id}'),
                    dense: true,
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFFE7F3EE),
                      child: Icon(
                        result.isRoom
                            ? Icons.meeting_room_outlined
                            : result.location.icon,
                        color: _primaryColor,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      result.title,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      result.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.north_west, size: 17),
                    onTap: () => onSelect(result),
                  );
                },
              ),
            ),
    );
  }
}

class _SelectedSearchLocation extends StatelessWidget {
  const _SelectedSearchLocation({
    required this.result,
    required this.onOpenDetails,
    required this.onDismiss,
  });

  final _MapSearchResult result;
  final VoidCallback onOpenDetails;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey('selected-map-location'),
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFD8E9DF)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 6, 11),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFFE7F3EE),
              child: Icon(
                result.isRoom
                    ? Icons.meeting_room_outlined
                    : result.location.icon,
                color: _primaryColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (result.isRoom)
                    Text(
                      result.subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  const SizedBox(height: 3),
                  Text(
                    result.information,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Detail lokasi',
              onPressed: onOpenDetails,
              icon: const Icon(Icons.arrow_forward_ios, size: 17),
            ),
            IconButton(
              tooltip: 'Tutup informasi lokasi',
              onPressed: onDismiss,
              icon: const Icon(Icons.close, size: 19),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationDetails extends StatelessWidget {
  const _LocationDetails({required this.location});

  final _MapLocation location;

  @override
  Widget build(BuildContext context) {
    final floors = location.roomFloors;

    return Scaffold(
      backgroundColor: _pageColor,
      appBar: AppBar(
        backgroundColor: _pageColor,
        surfaceTintColor: Colors.transparent,
        title: Text(
          location.isBuilding ? 'Detail Gedung' : 'Detail Lokasi',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Card(
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: Color(0xFFE4ECE7)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: const Color(0xFFE7F3EE),
                      child: Icon(
                        location.icon,
                        color: _primaryColor,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            location.name,
                            style: const TextStyle(
                              fontSize: 20,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            location.description,
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'Daftar Ruangan',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Ruangan dikelompokkan berdasarkan lantai dan fungsi.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            if (floors.isEmpty)
              _EmptyRoomList(location: location)
            else ...[
              for (var index = 0; index < floors.length; index++) ...[
                _FloorCard(floor: floors[index]),
                if (index < floors.length - 1)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Divider(height: 1, indent: 12, endIndent: 12),
                  ),
              ],
            ],
            const SizedBox(height: 10),
            Text(
              'Informasi ruangan dapat disesuaikan dengan data resmi kampus.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloorCard extends StatelessWidget {
  const _FloorCard({required this.floor});

  final _BuildingFloor floor;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE4ECE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.stairs_outlined,
                  color: _primaryColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    floor.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F3EE),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    floor.category,
                    style: const TextStyle(
                      color: _primaryColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final room in floor.rooms)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                minLeadingWidth: 24,
                leading: const Icon(
                  Icons.meeting_room_outlined,
                  color: _primaryColor,
                  size: 19,
                ),
                title: Text(room, style: const TextStyle(fontSize: 14)),
              ),
          ],
        ),
      ),
    );
  }
}

class _EmptyRoomList extends StatelessWidget {
  const _EmptyRoomList({required this.location});

  final _MapLocation location;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE4ECE7)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              location.isBuilding ? Icons.meeting_room_outlined : location.icon,
              color: _primaryColor,
              size: 28,
            ),
            const SizedBox(height: 10),
            Text(
              location.isBuilding
                  ? 'Data ruangan gedung ini belum tersedia.'
                  : 'Lokasi ini tidak memiliki daftar ruangan.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapLabel {
  const _MapLabel(
    this.x,
    this.y,
    this.text, {
    this.width = 120,
    this.align = TextAlign.left,
  });

  final double x;
  final double y;
  final String text;
  final double width;
  final TextAlign align;
}

class _CampusMapPainter extends CustomPainter {
  const _CampusMapPainter({
    this.selectedLocation,
    this.userPosition,
    this.userAccuracyRadius = 0,
    this.route,
  });

  final String? selectedLocation;
  final Offset? userPosition;
  final double userAccuracyRadius;
  final CampusRoute? route;

  static const List<_MapLabel> _labels = [
    _MapLabel(
      202,
      39,
      'Pos Satpam & Gerbang Belakang',
      width: 132,
      align: TextAlign.center,
    ),
    _MapLabel(248, 125, 'Kawasan Peternakan\n(Kandang Terpadu)', width: 132),
    _MapLabel(48, 166, 'Kawasan Green House\n& Pembibitan', width: 132),
    _MapLabel(81, 211, 'Gedung Smart Food Security (SFS)', width: 180),
    _MapLabel(323, 233, 'Embung POLINELA', width: 116, align: TextAlign.center),
    _MapLabel(
      112,
      320,
      'Gedung Kuliah Bersama (GKB)',
      width: 132,
      align: TextAlign.center,
    ),
    _MapLabel(
      375,
      421,
      'Gedung Bisnis\n(Ekonomi & Bisnis)',
      width: 120,
      align: TextAlign.center,
    ),
    _MapLabel(440, 442, 'Gedung Seroja', width: 82),
    _MapLabel(510, 474, 'Gedung Analisis', width: 90),
    _MapLabel(526, 509, 'Gedung Sakura', width: 82),
    _MapLabel(290, 541, 'PPA', width: 44, align: TextAlign.center),
    _MapLabel(403, 577, 'Gedung GSG', width: 78, align: TextAlign.center),
    _MapLabel(516, 563, 'Gedung H', width: 72),
    _MapLabel(
      347,
      639,
      'Gedung O\n(Perikanan & Kelautan)',
      width: 132,
      align: TextAlign.center,
    ),
    _MapLabel(470, 646, 'Masjid Albana Lama', width: 108),
    _MapLabel(547, 672, 'Masjid Albana', width: 88),
    _MapLabel(515, 706, 'Gedung CB', width: 72),
    _MapLabel(478, 711, 'Perpustakaan', width: 90, align: TextAlign.center),
    _MapLabel(510, 733, 'Gedung Administrasi', width: 130),
    _MapLabel(604, 719, 'Gedung Ki Hajar Dewantara (KHD)', width: 142),
    _MapLabel(
      523,
      799,
      'Gerbang Depan & Pos Satpam',
      width: 150,
      align: TextAlign.center,
    ),
    _MapLabel(
      739,
      661,
      'Gerbang Samping\nPos Satpam',
      width: 120,
      align: TextAlign.center,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / _mapCoordinates.width;
    final scaleY = size.height / _mapCoordinates.height;
    Offset point(double x, double y) =>
        Offset((x + _mapInset) * scaleX, (y + _mapInset) * scaleY);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFE8F0E4),
    );

    final campus = Path()
      ..moveTo(point(35, 29).dx, point(35, 29).dy)
      ..lineTo(point(679, 24).dx, point(679, 24).dy)
      ..lineTo(point(733, 166).dx, point(733, 166).dy)
      ..lineTo(point(712, 758).dx, point(712, 758).dy)
      ..lineTo(point(631, 813).dx, point(631, 813).dy)
      ..lineTo(point(98, 798).dx, point(98, 798).dy)
      ..lineTo(point(34, 644).dx, point(34, 644).dy)
      ..close();
    canvas.drawPath(campus, Paint()..color = const Color(0xFFDCEAD6));
    canvas.drawPath(
      campus,
      Paint()
        ..color = const Color(0xFFB8CEB2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * scaleX,
    );

    final greenhousePlot = Rect.fromLTWH(
      point(49, 142).dx,
      point(49, 142).dy,
      165 * scaleX,
      64 * scaleY,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(greenhousePlot, Radius.circular(6 * scaleX)),
      Paint()..color = const Color(0xFFB8D7AA),
    );
    final cropPaint = Paint()
      ..color = const Color(0xFF9BBE91)
      ..strokeWidth = 1.2 * scaleX;
    for (var i = 1; i <= 5; i++) {
      final x = greenhousePlot.left + greenhousePlot.width * i / 6;
      canvas.drawLine(
        Offset(x, greenhousePlot.top + 4 * scaleY),
        Offset(x, greenhousePlot.bottom - 4 * scaleY),
        cropPaint,
      );
    }

    final farmPlot = Rect.fromLTWH(
      point(292, 92).dx,
      point(292, 92).dy,
      122 * scaleX,
      83 * scaleY,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(farmPlot, Radius.circular(8 * scaleX)),
      Paint()..color = const Color(0xFFC8DDBB),
    );
    for (var i = 1; i <= 4; i++) {
      final y = farmPlot.top + farmPlot.height * i / 5;
      canvas.drawLine(
        Offset(farmPlot.left + 5 * scaleX, y),
        Offset(farmPlot.right - 5 * scaleX, y),
        cropPaint,
      );
    }

    final roads = Path()
      // Main route through the campus.
      ..moveTo(239, 56)
      ..lineTo(239, 255)
      ..cubicTo(239, 304, 282, 326, 282, 367)
      ..lineTo(282, 490)
      ..cubicTo(282, 514, 301, 532, 328, 532)
      ..lineTo(460, 532)
      ..lineTo(460, 687)
      ..lineTo(592, 687)
      ..lineTo(592, 840)
      // West-side loop, joined to the main route at both ends.
      ..moveTo(239, 192)
      ..lineTo(75, 192)
      ..cubicTo(68, 192, 63, 198, 63, 205)
      ..lineTo(63, 244)
      ..cubicTo(63, 251, 69, 257, 77, 257)
      ..lineTo(215, 255)
      ..cubicTo(225, 255, 233, 255, 239, 255)
      // West-side connectors.
      ..moveTo(282, 394)
      ..lineTo(71, 394)
      ..moveTo(282, 447)
      ..lineTo(169, 447)
      // Northern branch at the eastern junction.
      ..moveTo(384, 484)
      ..lineTo(442, 484)
      ..cubicTo(452, 484, 460, 492, 460, 502)
      ..lineTo(460, 532)
      // Curved spur from the central junction.
      ..moveTo(460, 532)
      ..cubicTo(480, 532, 510, 544, 510, 552)
      ..cubicTo(510, 568, 484, 600, 460, 600)
      // Southern connector from the central junction.
      ..moveTo(328, 532)
      ..lineTo(328, 600)
      ..cubicTo(328, 610, 336, 618, 346, 618)
      ..lineTo(460, 618)
      // Short eastern spur.
      ..moveTo(460, 636)
      ..lineTo(531, 636)
      // East-side connector and lower spur.
      ..moveTo(460, 687)
      ..lineTo(709, 687)
      ..moveTo(592, 768)
      ..lineTo(520, 768);
    final roadEdgePaint = Paint()
      ..color = const Color(0xFFDAE0DF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final roadPaint = Paint()
      ..color = const Color(0xFF929B9D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final roadMarkingPaint = Paint()
      ..color = const Color(0xFFF9FBF8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas
      ..save()
      ..translate(_mapInset * scaleX, _mapInset * scaleY)
      ..scale(scaleX, scaleY)
      ..drawPath(roads, roadEdgePaint)
      ..drawPath(roads, roadPaint);
    _drawDashedPath(canvas, roads, roadMarkingPaint, 15, 13);
    canvas.restore();

    _drawGate(canvas, point(239, 56), scaleX);
    _drawGate(canvas, point(592, 806), scaleX);
    _drawGate(canvas, point(709, 687), scaleX);
    _drawLabel(
      canvas,
      size,
      const _MapLabel(
        645,
        823,
        'PINTU KELUAR',
        width: 76,
        align: TextAlign.center,
      ),
      scaleX,
      scaleY,
      icon: Icons.logout_outlined,
    );

    final lakeRect = Rect.fromCenter(
      center: point(323, 242),
      width: 145 * scaleX,
      height: 116 * scaleY,
    );
    canvas.drawOval(lakeRect, Paint()..color = const Color(0xFF6AAFC1));
    canvas.drawOval(
      Rect.fromCenter(
        center: point(323, 242),
        width: 133 * scaleX,
        height: 104 * scaleY,
      ),
      Paint()..color = const Color(0xFF8CCBD4),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: point(323, 242),
        width: 112 * scaleX,
        height: 82 * scaleY,
      ),
      Paint()..color = const Color(0xFFA6DDE0),
    );
    canvas.drawOval(
      lakeRect,
      Paint()
        ..color = const Color(0xFF4E98AB)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * scaleX,
    );

    for (var i = 0; i < _locations.length; i++) {
      final location = _locations[i];
      if (location.name == 'Pos Satpam & Gerbang Belakang' ||
          location.name == 'Embung Polinela' ||
          location.name == 'PPA' ||
          location.name == 'Gerbang Depan & Pos Satpam' ||
          location.name == 'Gerbang Samping & Pos Satpam') {
        continue;
      }
      final center = point(location.position.dx, location.position.dy);
      final buildingRect = Rect.fromCenter(
        center: center,
        width: (i % 3 == 0 ? 31 : 25) * scaleX,
        height: (i % 4 == 0 ? 23 : 18) * scaleY,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          buildingRect.shift(Offset(0, 2 * scaleY)),
          Radius.circular(3 * scaleX),
        ),
        Paint()..color = const Color(0x330D3929),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(buildingRect, Radius.circular(3 * scaleX)),
        Paint()..color = const Color(0xFFF9F7EE),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            buildingRect.left,
            buildingRect.top,
            buildingRect.width,
            4 * scaleY,
          ),
          Radius.circular(3 * scaleX),
        ),
        Paint()..color = const Color(0xFF8CBE91),
      );
      canvas.drawRect(
        Rect.fromLTWH(
          center.dx - 3 * scaleX,
          center.dy + 2 * scaleY,
          6 * scaleX,
          buildingRect.height / 2 - 2 * scaleY,
        ),
        Paint()..color = const Color(0xFFD8E3D3),
      );
    }

    const trees = [
      Offset(91, 286),
      Offset(118, 291),
      Offset(153, 270),
      Offset(197, 284),
      Offset(350, 184),
      Offset(376, 195),
      Offset(570, 302),
      Offset(612, 323),
      Offset(662, 354),
      Offset(102, 626),
      Offset(145, 657),
      Offset(188, 617),
      Offset(357, 700),
      Offset(382, 719),
      Offset(429, 748),
      Offset(287, 107),
      Offset(310, 114),
      Offset(340, 102),
      Offset(84, 302),
      Offset(132, 307),
      Offset(180, 300),
      Offset(208, 286),
      Offset(364, 207),
      Offset(390, 219),
      Offset(616, 292),
      Offset(650, 310),
      Offset(687, 337),
      Offset(72, 526),
      Offset(111, 552),
      Offset(164, 570),
      Offset(209, 588),
      Offset(251, 600),
      Offset(89, 675),
      Offset(131, 690),
      Offset(169, 681),
      Offset(213, 704),
      Offset(293, 684),
      Offset(313, 716),
      Offset(350, 739),
      Offset(407, 759),
      Offset(483, 727),
      Offset(493, 753),
      Offset(675, 733),
      Offset(667, 762),
      Offset(550, 793),
    ];
    for (final tree in trees) {
      final center = point(tree.dx, tree.dy);
      canvas.drawCircle(
        center,
        7.5 * scaleX,
        Paint()..color = const Color(0x447A9B70),
      );
      canvas.drawCircle(
        center.translate(-1.3 * scaleX, -1.2 * scaleY),
        5.2 * scaleX,
        Paint()..color = const Color(0xFF7FA77C),
      );
      canvas.drawCircle(
        center.translate(1.7 * scaleX, 1.5 * scaleY),
        3.1 * scaleX,
        Paint()..color = const Color(0xFF5F8F68),
      );
    }

    if (route case final activeRoute?) {
      final routePath = Path();
      for (var index = 0; index < activeRoute.points.length; index++) {
        final routePoint = activeRoute.points[index];
        final canvasPoint = point(routePoint.dx, routePoint.dy);
        if (index == 0) {
          routePath.moveTo(canvasPoint.dx, canvasPoint.dy);
        } else {
          routePath.lineTo(canvasPoint.dx, canvasPoint.dy);
        }
      }

      canvas.drawPath(
        routePath,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12 * scaleX
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.drawPath(
        routePath,
        Paint()
          ..color = const Color(0xFF2878E5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7 * scaleX
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      if (activeRoute.points.isNotEmpty) {
        for (final endpoint in [
          (activeRoute.points.first, const Color(0xFF16834A)),
          (activeRoute.points.last, const Color(0xFFD84343)),
        ]) {
          final endpointPosition = point(endpoint.$1.dx, endpoint.$1.dy);
          canvas.drawCircle(
            endpointPosition,
            8 * scaleX,
            Paint()..color = Colors.white,
          );
          canvas.drawCircle(
            endpointPosition,
            5.5 * scaleX,
            Paint()..color = endpoint.$2,
          );
        }
      }
    }

    for (final location in _locations) {
      final locationPoint = point(
        location.mapMarkerPosition.dx,
        location.mapMarkerPosition.dy,
      );
      if (location.name == selectedLocation) {
        canvas.drawCircle(
          locationPoint,
          13 * scaleX,
          Paint()..color = _primaryColor.withValues(alpha: 0.35),
        );
      }
      canvas.drawCircle(
        locationPoint,
        location.name == selectedLocation ? 7 * scaleX : 6 * scaleX,
        Paint()..color = const Color(0xFFF9FCF7),
      );
      canvas.drawCircle(
        locationPoint,
        location.name == selectedLocation ? 4.8 * scaleX : 4 * scaleX,
        Paint()..color = _primaryColor,
      );
      canvas.drawCircle(
        locationPoint,
        1.4 * scaleX,
        Paint()..color = Colors.white,
      );
    }

    for (var index = 0; index < _labels.length; index++) {
      _drawLabel(
        canvas,
        size,
        _labels[index],
        scaleX,
        scaleY,
        icon: index < _locations.length ? _locations[index].icon : null,
      );
    }

    if (userPosition case final position?) {
      final center = point(position.dx, position.dy);
      canvas.drawCircle(
        center,
        userAccuracyRadius * scaleX,
        Paint()..color = const Color(0x332878E5),
      );
      canvas.drawCircle(center, 11 * scaleX, Paint()..color = Colors.white);
      canvas.drawCircle(
        center,
        8 * scaleX,
        Paint()
          ..color = const Color(0xFF2878E5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * scaleX,
      );
      canvas.drawCircle(
        center,
        4.5 * scaleX,
        Paint()..color = const Color(0xFF2878E5),
      );
    }
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint,
    double dashLength,
    double gapLength,
  ) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gapLength;
      }
    }
  }

  void _drawGate(Canvas canvas, Offset center, double scale) {
    final booth = Rect.fromCenter(
      center: center.translate(16 * scale, 9 * scale),
      width: 17 * scale,
      height: 13 * scale,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(booth, Radius.circular(2 * scale)),
      Paint()..color = const Color(0xFFF8F7EF),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(booth, Radius.circular(2 * scale)),
      Paint()
        ..color = const Color(0xFF4E765E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3 * scale,
    );
    final gatePaint = Paint()
      ..color = const Color(0xFFF5FAF5)
      ..strokeWidth = 2 * scale
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      center.translate(-9 * scale, 0),
      center.translate(9 * scale, 0),
      gatePaint,
    );
    for (var i = -6; i <= 6; i += 4) {
      canvas.drawLine(
        center.translate(i * scale, -4 * scale),
        center.translate(i * scale, 4 * scale),
        gatePaint,
      );
    }
  }

  void _drawLabel(
    Canvas canvas,
    Size size,
    _MapLabel label,
    double scaleX,
    double scaleY, {
    IconData? icon,
  }) {
    final maxWidth = math.min(label.width * scaleX * 1.15, size.width * 0.42);
    TextPainter? iconPainter;
    if (icon != null) {
      iconPainter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            color: const Color(0xFF18734D),
            fontSize: math.max(9, 10 * scaleX * 1.2),
            fontFamily: icon.fontFamily ?? 'MaterialIcons',
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      iconPainter.layout();
    }
    final iconGap = iconPainter == null ? 0.0 : 4.0;
    final textPainter =
        TextPainter(
          text: TextSpan(
            text: label.text,
            style: TextStyle(
              color: const Color(0xFF26352E),
              fontSize: math.max(7.5, 8.5 * scaleX * 1.2),
              height: 1.12,
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
          textAlign: label.align,
          maxLines: 3,
          ellipsis: '…',
        )..layout(
          maxWidth: math.max(
            24,
            maxWidth - (iconPainter?.width ?? 0) - iconGap,
          ),
        );
    final contentWidth =
        textPainter.width + (iconPainter?.width ?? 0) + iconGap;
    final contentHeight = math.max(
      textPainter.height,
      iconPainter?.height ?? 0,
    );

    var left = (label.x + _mapInset) * scaleX;
    if (label.align == TextAlign.center) left -= contentWidth / 2;
    if (label.align == TextAlign.right) left -= contentWidth;
    left = left.clamp(4, math.max(4, size.width - contentWidth - 4));
    final top = (label.y + _mapInset) * scaleY;
    final labelRect = Rect.fromLTWH(
      left - 4 * scaleX,
      top - 3 * scaleY,
      contentWidth + 8 * scaleX,
      contentHeight + 6 * scaleY,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(labelRect, Radius.circular(6 * scaleX)),
      Paint()
        ..color = const Color(0xF7FFFFFF)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 * scaleX),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(labelRect, Radius.circular(6 * scaleX)),
      Paint()
        ..color = const Color(0xFFD5E1DA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.7, scaleX * 0.8),
    );
    if (iconPainter != null) {
      iconPainter.paint(
        canvas,
        Offset(left, top + (contentHeight - iconPainter.height) / 2),
      );
    }
    textPainter.paint(
      canvas,
      Offset(left + (iconPainter?.width ?? 0) + iconGap, top),
    );
  }

  @override
  bool shouldRepaint(covariant _CampusMapPainter oldDelegate) =>
      oldDelegate.selectedLocation != selectedLocation ||
      oldDelegate.userPosition != userPosition ||
      oldDelegate.userAccuracyRadius != userAccuracyRadius ||
      oldDelegate.route != route;
}
