import 'dart:math' as math;

import 'package:flutter/material.dart';

double _polylineLength(List<Offset> points) {
  var length = 0.0;
  for (var index = 0; index < points.length - 1; index++) {
    length += (points[index + 1] - points[index]).distance;
  }
  return length;
}

class CampusRoadNode {
  const CampusRoadNode(this.id, this.position);

  final String id;
  final Offset position;
}

class CampusRoadEdge {
  CampusRoadEdge({
    required this.id,
    required this.from,
    required this.to,
    required this.name,
    required this.points,
  }) : length = _polylineLength(points);

  final String id;
  final String from;
  final String to;
  final String name;
  final List<Offset> points;
  final double length;
}

class CampusRouteStep {
  const CampusRouteStep({required this.instruction, required this.distance});

  final String instruction;
  final double distance;
}

class CampusRoute {
  const CampusRoute({
    required this.points,
    required this.distance,
    required this.startAccessDistance,
    required this.destinationAccessDistance,
    required this.steps,
    this.startAccessPoint,
    this.destinationAccessPoint,
    this.roadPoints = const [],
  });

  final List<Offset> points;
  final double distance;
  final double startAccessDistance;
  final double destinationAccessDistance;
  final List<CampusRouteStep> steps;
  final Offset? startAccessPoint;
  final Offset? destinationAccessPoint;
  final List<Offset> roadPoints;
}

class CampusRoadNetwork {
  CampusRoadNetwork._();

  static const double maximumAccessDistance = 55;
  static const double _bezierSegmentLength = 8;

  static const Map<String, Offset> locationRoadAccess = {
    'Pos Satpam & Gerbang Belakang': Offset(239, 56),
    'Green House & Pembibitan': Offset(75, 192),
    'Gedung Smart Food Security (SFS)': Offset(239, 255),
    'Embung Polinela': Offset(282, 447),
    'Gedung Kuliah Bersama (GKB)': Offset(239, 255),
    'Gedung Ekbis': Offset(282, 447),
    'Gedung Seroja': Offset(460, 502),
    'Gedung Analisis': Offset(510, 552),
    'Gedung Sakura': Offset(510, 552),
    'PPA': Offset(328, 532),
    'Gedung GSG': Offset(460, 600),
    'Gedung H': Offset(510, 552),
    'Gedung O': Offset(460, 618),
    'Masjid Albana Lama': Offset(460, 636),
    'Masjid Albana': Offset(592, 687),
    'Gedung CB': Offset(520, 768),
    'Perpustakaan': Offset(520, 768),
    'Gedung Administrasi': Offset(592, 687),
    'Gedung Ki Hajar Dewantara (KHD)': Offset(592, 687),
    'Gerbang Depan & Pos Satpam': Offset(592, 840),
    'Gerbang Samping & Pos Satpam': Offset(709, 687),
  };

  static const List<CampusRoadNode> nodes = [
    CampusRoadNode('back_gate', Offset(239, 56)),
    CampusRoadNode('west_junction', Offset(239, 192)),
    CampusRoadNode('west_north', Offset(75, 192)),
    CampusRoadNode('west_top_curve', Offset(63, 205)),
    CampusRoadNode('west_bottom_curve', Offset(63, 244)),
    CampusRoadNode('west_south', Offset(77, 257)),
    CampusRoadNode('west_south_join', Offset(215, 255)),
    CampusRoadNode('main_west_join', Offset(239, 255)),
    CampusRoadNode('main_upper_bend', Offset(282, 367)),
    CampusRoadNode('west_upper_connector', Offset(282, 394)),
    CampusRoadNode('west_upper_end', Offset(71, 394)),
    CampusRoadNode('west_lower_connector', Offset(282, 447)),
    CampusRoadNode('west_lower_end', Offset(169, 447)),
    CampusRoadNode('main_lower_bend', Offset(282, 490)),
    CampusRoadNode('main_center', Offset(328, 532)),
    CampusRoadNode('east_branch_start', Offset(384, 484)),
    CampusRoadNode('east_branch_bend', Offset(442, 484)),
    CampusRoadNode('east_branch_curve', Offset(460, 502)),
    CampusRoadNode('east_center', Offset(460, 532)),
    CampusRoadNode('east_spur_curve', Offset(510, 552)),
    CampusRoadNode('east_spur_end', Offset(460, 600)),
    CampusRoadNode('south_branch_start', Offset(328, 600)),
    CampusRoadNode('south_branch_curve', Offset(346, 618)),
    CampusRoadNode('south_branch_end', Offset(460, 618)),
    CampusRoadNode('east_short_start', Offset(460, 636)),
    CampusRoadNode('east_short_end', Offset(531, 636)),
    CampusRoadNode('main_south_junction', Offset(460, 687)),
    CampusRoadNode('front_road_bend', Offset(592, 687)),
    CampusRoadNode('east_gate', Offset(709, 687)),
    CampusRoadNode('front_gate', Offset(592, 840)),
    CampusRoadNode('lower_spur_start', Offset(592, 768)),
    CampusRoadNode('lower_spur_end', Offset(520, 768)),
  ];

  static final Map<String, CampusRoadNode> _nodesById = {
    for (final node in nodes) node.id: node,
  };

  static final List<CampusRoadEdge> edges = [
    _line('back_road', 'back_gate', 'west_junction', 'Jalan utama kampus'),
    _line(
      'main_upper_vertical',
      'west_junction',
      'main_west_join',
      'Jalan utama kampus',
    ),
    _line('west_north_road', 'west_junction', 'west_north', 'Jalan sisi barat'),
    _curve(
      'west_top_turn',
      'west_north',
      'west_top_curve',
      'Jalan sisi barat',
      const Offset(68, 192),
      const Offset(63, 198),
    ),
    _line(
      'west_vertical_road',
      'west_top_curve',
      'west_bottom_curve',
      'Jalan sisi barat',
    ),
    _curve(
      'west_bottom_turn',
      'west_bottom_curve',
      'west_south',
      'Jalan sisi barat',
      const Offset(63, 251),
      const Offset(69, 257),
    ),
    _line(
      'west_south_road',
      'west_south',
      'west_south_join',
      'Jalan sisi barat',
    ),
    _curve(
      'west_join_turn',
      'west_south_join',
      'main_west_join',
      'Jalan sisi barat',
      const Offset(225, 255),
      const Offset(233, 255),
    ),
    _curve(
      'main_north_curve',
      'main_west_join',
      'main_upper_bend',
      'Jalan utama kampus',
      const Offset(239, 304),
      const Offset(282, 326),
    ),
    _line(
      'main_middle_upper',
      'main_upper_bend',
      'west_upper_connector',
      'Jalan utama kampus',
    ),
    _line(
      'main_middle_center',
      'west_upper_connector',
      'west_lower_connector',
      'Jalan utama kampus',
    ),
    _line(
      'main_middle_lower',
      'west_lower_connector',
      'main_lower_bend',
      'Jalan utama kampus',
    ),
    _line(
      'west_upper_connector',
      'west_upper_connector',
      'west_upper_end',
      'Jalan penghubung barat',
    ),
    _line(
      'west_lower_connector',
      'west_lower_connector',
      'west_lower_end',
      'Jalan penghubung barat',
    ),
    _curve(
      'main_center_curve',
      'main_lower_bend',
      'main_center',
      'Jalan utama kampus',
      const Offset(282, 514),
      const Offset(301, 532),
    ),
    _line(
      'main_center_road',
      'main_center',
      'east_center',
      'Jalan utama kampus',
    ),
    _line(
      'east_branch_road',
      'east_branch_start',
      'east_branch_bend',
      'Jalan sisi timur',
    ),
    _curve(
      'east_branch_turn',
      'east_branch_bend',
      'east_branch_curve',
      'Jalan sisi timur',
      const Offset(452, 484),
      const Offset(460, 492),
    ),
    _line(
      'east_branch_join',
      'east_branch_curve',
      'east_center',
      'Jalan sisi timur',
    ),
    _curve(
      'east_spur_first_curve',
      'east_center',
      'east_spur_curve',
      'Jalan penghubung timur',
      const Offset(480, 532),
      const Offset(510, 544),
    ),
    _curve(
      'east_spur_second_curve',
      'east_spur_curve',
      'east_spur_end',
      'Jalan penghubung timur',
      const Offset(510, 568),
      const Offset(484, 600),
    ),
    _line(
      'south_branch_road',
      'main_center',
      'south_branch_start',
      'Jalan penghubung selatan',
    ),
    _curve(
      'south_branch_turn',
      'south_branch_start',
      'south_branch_curve',
      'Jalan penghubung selatan',
      const Offset(328, 610),
      const Offset(336, 618),
    ),
    _line(
      'south_branch_end_road',
      'south_branch_curve',
      'south_branch_end',
      'Jalan penghubung selatan',
    ),
    _line(
      'east_short_spur',
      'east_short_start',
      'east_short_end',
      'Jalan penghubung timur',
    ),
    _line(
      'east_main_upper',
      'east_center',
      'south_branch_end',
      'Jalan utama kampus',
    ),
    _line(
      'east_main_middle',
      'south_branch_end',
      'east_short_start',
      'Jalan utama kampus',
    ),
    _line(
      'east_main_lower',
      'east_short_start',
      'main_south_junction',
      'Jalan utama kampus',
    ),
    _line(
      'east_spur_connector',
      'east_spur_end',
      'south_branch_end',
      'Jalan penghubung timur',
    ),
    _line(
      'east_gate_road',
      'main_south_junction',
      'east_gate',
      'Jalan sisi timur',
    ),
    _line(
      'front_road_east',
      'main_south_junction',
      'front_road_bend',
      'Jalan utama kampus',
    ),
    _line(
      'front_road_south_upper',
      'front_road_bend',
      'lower_spur_start',
      'Jalan utama kampus',
    ),
    _line(
      'front_road_south_lower',
      'lower_spur_start',
      'front_gate',
      'Jalan utama kampus',
    ),
    _line(
      'lower_spur_road',
      'lower_spur_start',
      'lower_spur_end',
      'Jalan penghubung selatan',
    ),
  ];

  static CampusRoadEdge _line(String id, String from, String to, String name) =>
      CampusRoadEdge(
        id: id,
        from: from,
        to: to,
        name: name,
        points: [_nodesById[from]!.position, _nodesById[to]!.position],
      );

  static CampusRoadEdge _curve(
    String id,
    String from,
    String to,
    String name,
    Offset control1,
    Offset control2,
  ) {
    final start = _nodesById[from]!.position;
    final end = _nodesById[to]!.position;
    final segmentCount = math.max(
      4,
      (_cubicLength(start, control1, control2, end) / _bezierSegmentLength)
          .ceil(),
    );
    return CampusRoadEdge(
      id: id,
      from: from,
      to: to,
      name: name,
      points: [
        for (var index = 0; index <= segmentCount; index++)
          _cubicPoint(start, control1, control2, end, index / segmentCount),
      ],
    );
  }

  static Offset _cubicPoint(
    Offset start,
    Offset control1,
    Offset control2,
    Offset end,
    double t,
  ) {
    final u = 1 - t;
    return start * (u * u * u) +
        control1 * (3 * u * u * t) +
        control2 * (3 * u * t * t) +
        end * (t * t * t);
  }

  static double _cubicLength(
    Offset start,
    Offset control1,
    Offset control2,
    Offset end,
  ) {
    var length = 0.0;
    var previous = start;
    for (var index = 1; index <= 32; index++) {
      final point = _cubicPoint(start, control1, control2, end, index / 32);
      length += (point - previous).distance;
      previous = point;
    }
    return length;
  }


static CampusRoute? findRoute({
  required Offset start,
  required String startName,
  required Offset destination,
  required String destinationName,
}) {
  final startPreferred = locationRoadAccess[startName];
  final destinationPreferred = locationRoadAccess[destinationName];

  final startSnap = _nearestRoadPoint(
    startPreferred ?? start,
    accessPoint: start,
  );

  final destinationSnap = _nearestRoadPoint(
    destinationPreferred ?? destination,
    accessPoint: destination,
  );

  if (startSnap == null ||
      destinationSnap == null ||
      startSnap.distance > maximumAccessDistance ||
      destinationSnap.distance > maximumAccessDistance) {
    return null;
  }

  final candidates = <_RouteCandidate>[];

  // Jika titik awal dan tujuan berada pada jalan yang sama.
  if (startSnap.edge.id == destinationSnap.edge.id) {
    final roadPoints = _subline(
      startSnap.edge,
      startSnap.along,
      destinationSnap.along,
    );

    final points = <Offset>[
      start,
      ...roadPoints,
      destination,
    ];

    candidates.add(
      _RouteCandidate(
        points,
        _polylineLength(points),
        const [],
        roadPoints,
      ),
    );
  }

  // Cari jalur terbaik melalui jaringan jalan.
  for (final startAtFrom in [true, false]) {
    final startNode = startAtFrom
        ? startSnap.edge.from
        : startSnap.edge.to;

    final startAlong = startAtFrom
        ? 0.0
        : startSnap.edge.length;

    final startPart = _subline(
      startSnap.edge,
      startSnap.along,
      startAlong,
    );

    for (final destinationAtFrom in [true, false]) {
      final destinationNode = destinationAtFrom
          ? destinationSnap.edge.from
          : destinationSnap.edge.to;

      final destinationAlong = destinationAtFrom
          ? 0.0
          : destinationSnap.edge.length;

      final destinationPart = _subline(
        destinationSnap.edge,
        destinationAlong,
        destinationSnap.along,
      );

      final middle = _shortestPath(
        startNode,
        destinationNode,
      );

      if (middle == null) continue;

      // Titik lengkap untuk perhitungan jarak dan navigasi.
      final points = <Offset>[
        start,
        ...startPart,
      ];

      for (final item in middle.$2) {
        final edge = item.edge;

        final forward = item.from == edge.from;

        final edgePoints = forward
            ? edge.points
            : edge.points.reversed.toList();

        _appendPoints(points, edgePoints);
      }

      _appendPoints(points, destinationPart);
      _appendPoints(points, [destination]);

      final distance = _polylineLength(points);

      // Titik khusus garis biru.
      // Hanya mengikuti jalur jalan, tanpa memotong
      // langsung dari lokasi gedung ke jalan.
      final roadPoints = <Offset>[
        startSnap.point,
      ];

      // Jalur dari titik awal menuju persimpangan.
      _appendPoints(roadPoints, startPart);

      // Jalur utama antar-persimpangan.
      for (final item in middle.$2) {
        final edge = item.edge;

        final forward = item.from == edge.from;

        final edgePoints = forward
            ? edge.points
            : edge.points.reversed.toList();

        _appendPoints(roadPoints, edgePoints);
      }

      // Jalur dari persimpangan menuju akses tujuan.
      _appendPoints(roadPoints, destinationPart);
      _appendPoints(roadPoints, [
        destinationSnap.point,
      ]);

      candidates.add(
        _RouteCandidate(
          points,
          distance,
          middle.$2,
          roadPoints,
        ),
      );
    }
  }

  if (candidates.isEmpty) return null;

  candidates.sort(
    (a, b) => a.distance.compareTo(b.distance),
  );

  final best = candidates.first;

  return CampusRoute(
    points: best.points,
    distance: best.distance,
    startAccessDistance: startSnap.distance,
    destinationAccessDistance: destinationSnap.distance,
    startAccessPoint: startSnap.point,
    destinationAccessPoint: destinationSnap.point,
    roadPoints: best.roadPoints,
    steps: _buildSteps(
      best,
      startName: startName,
      destinationName: destinationName,
    ),
  );
}

  static _RoadSnap? _nearestRoadPoint(Offset point, {Offset? accessPoint}) {
    _RoadSnap? closest;
    for (final edge in edges) {
      final snap = _projectToEdge(point, edge);
      if (closest == null || snap.distance < closest.distance) {
        closest = snap;
      }
    }
    if (closest != null && accessPoint != null) {
      return _RoadSnap(
        closest.edge,
        closest.point,
        closest.along,
        (accessPoint - closest.point).distance,
      );
    }
    return closest;
  }

  static _RoadSnap _projectToEdge(Offset point, CampusRoadEdge edge) {
    var accumulated = 0.0;
    var bestDistance = double.infinity;
    var bestAlong = 0.0;
    var bestPoint = edge.points.first;

    for (var index = 0; index < edge.points.length - 1; index++) {
      final from = edge.points[index];
      final to = edge.points[index + 1];
      final vector = to - from;
      final lengthSquared = vector.distanceSquared;
      final ratio = lengthSquared == 0
          ? 0.0
          : ((point - from).dx * vector.dx + (point - from).dy * vector.dy) /
                lengthSquared;
      final t = ratio.clamp(0.0, 1.0).toDouble();
      final projected = from + vector * t;
      final distance = (point - projected).distance;
      final segmentLength = math.sqrt(lengthSquared);
      if (distance < bestDistance) {
        bestDistance = distance;
        bestAlong = accumulated + segmentLength * t;
        bestPoint = projected;
      }
      accumulated += segmentLength;
    }
    return _RoadSnap(edge, bestPoint, bestAlong, bestDistance);
  }

  static List<Offset> _subline(
    CampusRoadEdge edge,
    double fromDistance,
    double toDistance,
  ) {
    final reversed = fromDistance > toDistance;
    final low = math.min(fromDistance, toDistance);
    final high = math.max(fromDistance, toDistance);
    final points = <Offset>[_pointAtDistance(edge, low)];
    var accumulated = 0.0;
    for (var index = 0; index < edge.points.length - 1; index++) {
      accumulated += (edge.points[index + 1] - edge.points[index]).distance;
      if (accumulated > low && accumulated < high) {
        points.add(edge.points[index + 1]);
      }
    }
    if (high > low) points.add(_pointAtDistance(edge, high));
    if (reversed) return points.reversed.toList();
    return points;
  }

  static Offset _pointAtDistance(CampusRoadEdge edge, double distance) {
    var remaining = distance.clamp(0.0, edge.length).toDouble();
    for (var index = 0; index < edge.points.length - 1; index++) {
      final from = edge.points[index];
      final to = edge.points[index + 1];
      final length = (to - from).distance;
      if (remaining <= length || index == edge.points.length - 2) {
        if (length == 0) return from;
        return from + (to - from) * (remaining / length);
      }
      remaining -= length;
    }
    return edge.points.last;
  }

  static (double, List<_DirectedEdge>)? _shortestPath(
    String start,
    String destination,
  ) {
    final distances = {for (final node in nodes) node.id: double.infinity};
    final previous = <String, _DirectedEdge>{};
    final unvisited = nodes.map((node) => node.id).toSet();
    distances[start] = 0;

    while (unvisited.isNotEmpty) {
      String? current;
      var currentDistance = double.infinity;
      for (final node in unvisited) {
        final distance = distances[node]!;
        if (distance < currentDistance) {
          current = node;
          currentDistance = distance;
        }
      }
      if (current == null || currentDistance == double.infinity) break;
      if (current == destination) break;
      unvisited.remove(current);

      for (final edge in edges) {
        final neighbor = edge.from == current
            ? edge.to
            : edge.to == current
            ? edge.from
            : null;
        if (neighbor == null || !unvisited.contains(neighbor)) continue;
        final alternative = currentDistance + edge.length;
        if (alternative < distances[neighbor]!) {
          distances[neighbor] = alternative;
          previous[neighbor] = _DirectedEdge(edge, current, neighbor);
        }
      }
    }

    if (distances[destination] == double.infinity) return null;
    final path = <_DirectedEdge>[];
    var current = destination;
    while (current != start) {
      final edge = previous[current];
      if (edge == null) return null;
      path.add(edge);
      current = edge.from;
    }
    return (distances[destination]!, path.reversed.toList());
  }

  static List<CampusRouteStep> _buildSteps(
    _RouteCandidate route, {
    required String startName,
    required String destinationName,
  }) {
    if (route.edges.isEmpty) {
      return [
        CampusRouteStep(
          instruction: 'Mulai dari akses jalan terdekat $startName.',
          distance: 0,
        ),
        CampusRouteStep(
          instruction: 'Ikuti jalan yang sama menuju $destinationName.',
          distance: route.distance,
        ),
        CampusRouteStep(
          instruction: 'Tiba di akses jalan terdekat $destinationName.',
          distance: 0,
        ),
      ];
    }
    final steps = <CampusRouteStep>[
      CampusRouteStep(
        instruction: 'Mulai dari akses jalan terdekat $startName.',
        distance: 0,
      ),
    ];
    for (final directed in route.edges) {
      final edge = directed.edge;
      steps.add(
        CampusRouteStep(
          instruction: 'Lanjutkan melalui ${edge.name}.',
          distance: edge.length,
        ),
      );
    }
    steps.add(
      CampusRouteStep(
        instruction: 'Tiba di akses jalan terdekat $destinationName.',
        distance: 0,
      ),
    );
    return steps;
  }

  static void _appendPoints(List<Offset> target, List<Offset> points) {
    for (final point in points) {
      if (target.isEmpty || (target.last - point).distance > 0.001) {
        target.add(point);
      }
    }
  }
}

class _RoadSnap {
  const _RoadSnap(this.edge, this.point, this.along, this.distance);

  final CampusRoadEdge edge;
  final Offset point;
  final double along;
  final double distance;
}

class _DirectedEdge {
  const _DirectedEdge(this.edge, this.from, this.to);

  final CampusRoadEdge edge;
  final String from;
  final String to;
}

class _RouteCandidate {
  const _RouteCandidate(
    this.points,
    this.distance,
    this.edges,
    this.roadPoints,
  );

  final List<Offset> points;
  final double distance;
  final List<_DirectedEdge> edges;
  final List<Offset> roadPoints;
}
