import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const TravelGuideApp());
}

typedef TravelMapBuilder =
    Widget Function(
      BuildContext context,
      Set<Marker> markers,
      void Function(LatLng position) onMapTap,
    );

class TravelGuideApp extends StatelessWidget {
  const TravelGuideApp({super.key, this.mapBuilder});

  final TravelMapBuilder? mapBuilder;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Travel Guide',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF146C63),
          secondary: const Color(0xFFE0A72E),
        ),
        useMaterial3: true,
      ),
      home: MapNotesPage(mapBuilder: mapBuilder),
    );
  }
}

class TravelSpot {
  const TravelSpot({
    required this.id,
    required this.title,
    required this.note,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String note;
  final double latitude;
  final double longitude;
  final DateTime createdAt;

  LatLng get position => LatLng(latitude, longitude);

  TravelSpot copyWith({
    String? title,
    String? note,
    double? latitude,
    double? longitude,
  }) {
    return TravelSpot(
      id: id,
      title: title ?? this.title,
      note: note ?? this.note,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'note': note,
      'latitude': latitude,
      'longitude': longitude,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory TravelSpot.fromJson(Map<String, dynamic> json) {
    return TravelSpot(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Untitled place',
      note: json['note'] as String? ?? '',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class SpotStorage {
  static const _spotsKey = 'saved_travel_spots';

  Future<List<TravelSpot>> loadSpots() async {
    final preferences = await SharedPreferences.getInstance();
    final encodedSpots = preferences.getStringList(_spotsKey) ?? const [];

    return encodedSpots
        .map(
          (spot) => TravelSpot.fromJson(
            Map<String, dynamic>.from(jsonDecode(spot) as Map),
          ),
        )
        .toList()
      ..sort((first, second) => second.createdAt.compareTo(first.createdAt));
  }

  Future<void> saveSpots(List<TravelSpot> spots) async {
    final preferences = await SharedPreferences.getInstance();
    final encodedSpots = spots
        .map((spot) => jsonEncode(spot.toJson()))
        .toList(growable: false);

    await preferences.setStringList(_spotsKey, encodedSpots);
  }
}

class MapNotesPage extends StatefulWidget {
  const MapNotesPage({super.key, this.mapBuilder});

  final TravelMapBuilder? mapBuilder;

  @override
  State<MapNotesPage> createState() => _MapNotesPageState();
}

class _MapNotesPageState extends State<MapNotesPage> {
  static const _initialCameraPosition = CameraPosition(
    target: LatLng(32.0853, 34.7818),
    zoom: 11,
  );

  final SpotStorage _storage = SpotStorage();
  final List<TravelSpot> _spots = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSavedSpots();
  }

  Future<void> _loadSavedSpots() async {
    final spots = await _storage.loadSpots();

    if (!mounted) {
      return;
    }

    setState(() {
      _spots
        ..clear()
        ..addAll(spots);
      _isLoading = false;
    });
  }

  Future<void> _saveSpot(TravelSpot spot) async {
    setState(() {
      final existingIndex = _spots.indexWhere(
        (existingSpot) => existingSpot.id == spot.id,
      );

      if (existingIndex == -1) {
        _spots.insert(0, spot);
      } else {
        _spots[existingIndex] = spot;
      }
    });

    await _storage.saveSpots(_spots);
  }

  Future<void> _deleteSpot(TravelSpot spot) async {
    setState(() {
      _spots.removeWhere((existingSpot) => existingSpot.id == spot.id);
    });

    await _storage.saveSpots(_spots);
  }

  Set<Marker> _buildMarkers() {
    return _spots
        .map(
          (spot) => Marker(
            markerId: MarkerId(spot.id),
            position: spot.position,
            infoWindow: InfoWindow(title: spot.title, snippet: spot.note),
            onTap: () => _openSpotEditor(position: spot.position, spot: spot),
          ),
        )
        .toSet();
  }

  Future<void> _openSpotEditor({
    required LatLng position,
    TravelSpot? spot,
  }) async {
    final savedSpot = await showModalBottomSheet<TravelSpot>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        return SpotEditorSheet(position: position, spot: spot);
      },
    );

    if (savedSpot != null) {
      await _saveSpot(savedSpot);
    }
  }

  Future<void> _confirmDelete(TravelSpot spot) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete note?'),
          content: Text('Remove "${spot.title}" from your saved places?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete == true) {
      await _deleteSpot(spot);
    }
  }

  @override
  Widget build(BuildContext context) {
    final markers = _buildMarkers();

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child:
                widget.mapBuilder?.call(context, markers, (position) {
                  _openSpotEditor(position: position);
                }) ??
                GoogleMap(
                  initialCameraPosition: _initialCameraPosition,
                  mapToolbarEnabled: false,
                  myLocationButtonEnabled: false,
                  markers: markers,
                  onTap: (position) => _openSpotEditor(position: position),
                ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.travel_explore,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Travel Guide',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_isLoading)
                        const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      else
                        Text(
                          '${_spots.length}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SavedPlacesPanel(
              spots: _spots,
              isLoading: _isLoading,
              onEditSpot: (spot) {
                _openSpotEditor(position: spot.position, spot: spot);
              },
              onDeleteSpot: _confirmDelete,
            ),
          ),
        ],
      ),
    );
  }
}

class SpotEditorSheet extends StatefulWidget {
  const SpotEditorSheet({super.key, required this.position, this.spot});

  final LatLng position;
  final TravelSpot? spot;

  @override
  State<SpotEditorSheet> createState() => _SpotEditorSheetState();
}

class _SpotEditorSheetState extends State<SpotEditorSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.spot?.title ?? '');
    _noteController = TextEditingController(text: widget.spot?.note ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _save() {
    final title = _titleController.text.trim();
    final note = _noteController.text.trim();
    final now = DateTime.now();

    Navigator.of(context).pop(
      TravelSpot(
        id: widget.spot?.id ?? now.microsecondsSinceEpoch.toString(),
        title: title.isEmpty ? 'Untitled place' : title,
        note: note,
        latitude: widget.position.latitude,
        longitude: widget.position.longitude,
        createdAt: widget.spot?.createdAt ?? now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.add_location_alt_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.spot == null ? 'Save this place' : 'Edit saved place',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _titleController,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Place name',
              prefixIcon: Icon(Icons.place_outlined),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _noteController,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
              labelText: 'Notes',
              prefixIcon: Icon(Icons.notes_outlined),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '${widget.position.latitude.toStringAsFixed(5)}, '
            '${widget.position.longitude.toStringAsFixed(5)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save note'),
            ),
          ),
        ],
      ),
    );
  }
}

class SavedPlacesPanel extends StatelessWidget {
  const SavedPlacesPanel({
    super.key,
    required this.spots,
    required this.isLoading,
    required this.onEditSpot,
    required this.onDeleteSpot,
  });

  final List<TravelSpot> spots;
  final bool isLoading;
  final ValueChanged<TravelSpot> onEditSpot;
  final ValueChanged<TravelSpot> onDeleteSpot;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(maxHeight: 260),
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: isLoading
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              )
            : spots.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Tap the map to save a travel note.'),
              )
            : ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: spots.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final spot = spots[index];

                  return ListTile(
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(
                      spot.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      spot.note.isEmpty
                          ? '${spot.latitude.toStringAsFixed(5)}, '
                                '${spot.longitude.toStringAsFixed(5)}'
                          : spot.note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => onEditSpot(spot),
                    trailing: IconButton(
                      tooltip: 'Delete',
                      onPressed: () => onDeleteSpot(spot),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
