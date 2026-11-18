import 'package:flutter/material.dart';

import 'map_page.dart';

const Color _primaryColor = Color(0xFF087F5B);
const Color _pageColor = Color(0xFFF5F7F6);

void main() {
  runApp(const PetaPLApp());
}

class PetaPLApp extends StatelessWidget {
  const PetaPLApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PETA-PL',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: _primaryColor),
        scaffoldBackgroundColor: _pageColor,
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class _CampusPlace {
  const _CampusPlace(this.name, this.description, this.icon);

  final String name;
  final String description;
  final IconData icon;
}

const List<_CampusPlace> _campusPlaces = [
  _CampusPlace(
    'Gerbang Utama',
    'Pintu masuk utama kampus Polinela.',
    Icons.door_front_door_outlined,
  ),
  _CampusPlace(
    'Gedung Sekura',
    'Laboratorium dan ruang kelas.',
    Icons.apartment,
  ),
  _CampusPlace(
    'Gedung Kuliah',
    'Gedung untuk kegiatan perkuliahan.',
    Icons.school_outlined,
  ),
  _CampusPlace(
    'Perpustakaan',
    'Fasilitas membaca dan mencari referensi.',
    Icons.local_library_outlined,
  ),
  _CampusPlace(
    'Gedung Administrasi',
    'Area pelayanan administrasi kampus.',
    Icons.business_outlined,
  ),
];

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _query = '';

  List<_CampusPlace> get _searchResults {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return const [];
    return _campusPlaces
        .where(
          (place) =>
              place.name.toLowerCase().contains(query) ||
              place.description.toLowerCase().contains(query),
        )
        .toList();
  }

  void _openMap() {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const MapPage()),
    );
  }

  void _openAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'PETA-PL',
      applicationVersion: '1.0.0',
      children: const [
        Text(
          'Peta Digital Polinela membantu mahasiswa baru dan pengunjung '
          'menemukan lokasi gedung serta informasi ruangan di kampus.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final results = _searchResults;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: _primaryColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.explore_outlined,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PETA-PL',
                        style: TextStyle(
                          color: _primaryColor,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'Politeknik Negeri Lampung',
                        style: TextStyle(fontSize: 9, color: Colors.black54),
                      ),
                    ],
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Tentang aplikasi',
                    onPressed: _openAbout,
                    icon: const Icon(Icons.info_outline, size: 18),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Jelajahi kampus,\nlebih mudah.',
                style: TextStyle(
                  fontSize: 21,
                  height: 1.08,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Temukan gedung dan ruangan yang kamu cari di Polinela.',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
              ),
              const SizedBox(height: 14),
              TextField(
                onChanged: (value) => setState(() => _query = value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari gedung atau fasilitas...',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 36,
                  ),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: () => setState(() => _query = ''),
                          icon: const Icon(Icons.close),
                        ),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 36,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (_query.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                _SearchResults(
                  results: results,
                  onSelect: () {
                    FocusScope.of(context).unfocus();
                    _openMap();
                  },
                ),
              ],
              const SizedBox(height: 16),
              _MapPromoCard(onTap: _openMap),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Jelajahi',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _openMap,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Lihat peta'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: _MenuCard(
                      icon: Icons.apartment,
                      title: 'Daftar Gedung',
                      onTap: _openMap,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MenuCard(
                      icon: Icons.door_front_door_outlined,
                      title: 'Gerbang',
                      onTap: _openMap,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Lokasi populer',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              ..._campusPlaces
                  .skip(1)
                  .take(3)
                  .map((place) => _PlaceTile(place: place, onTap: _openMap)),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Informasi lokasi masih berupa data contoh.',
                  style: TextStyle(fontSize: 9, color: Colors.grey.shade600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({required this.results, required this.onSelect});

  final List<_CampusPlace> results;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 1,
      child: results.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Lokasi tidak ditemukan. Coba kata kunci lain.'),
            )
          : Column(
              children: results
                  .map(
                    (place) => ListTile(
                      leading: Icon(place.icon, color: _primaryColor),
                      title: Text(place.name),
                      subtitle: Text(place.description),
                      onTap: onSelect,
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              Icon(icon, size: 18, color: _primaryColor),
              const SizedBox(height: 4),
              Text(title, style: const TextStyle(fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({required this.place, required this.onTap});

  final _CampusPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(top: 5),
      color: Colors.white,
      elevation: 0,
      child: ListTile(
        onTap: onTap,
        dense: true,
        visualDensity: const VisualDensity(vertical: -1),
        leading: CircleAvatar(
          radius: 15,
          backgroundColor: const Color(0xFFE7F3EE),
          child: Icon(place.icon, color: _primaryColor),
        ),
        title: Text(
          place.name,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          place.description,
          style: const TextStyle(fontSize: 10),
        ),
        trailing: const Icon(Icons.chevron_right, size: 18),
      ),
    );
  }
}

class _MapPromoCard extends StatelessWidget {
  const _MapPromoCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _primaryColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'PETA INTERAKTIF',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 8,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.7,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Bingung cari gedung?',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Ketuk lokasi di denah untuk melihat detailnya.',
                      style: TextStyle(color: Colors.white70, fontSize: 9),
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      children: [
                        Text(
                          'Buka peta',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 17,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.map_outlined, color: Colors.white24, size: 48),
            ],
          ),
        ),
      ),
    );
  }
}
