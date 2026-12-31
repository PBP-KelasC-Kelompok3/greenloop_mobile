import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../network/api_client.dart';
import '../../shared/theme/greenloop_theme.dart';

/// The selected map point and its human-readable OpenStreetMap address.
class DeliveryAddressSelection {
  const DeliveryAddressSelection({
    required this.point,
    this.label = '',
    this.regionQuery = '',
  });

  final LatLng point;
  final String label;
  final String regionQuery;

  String get coordinates =>
      '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}';

  String addressForOrder(String streetAddress) {
    final parts = <String>[
      streetAddress.trim(),
      if (label.trim().isNotEmpty) 'Titik peta: ${label.trim()}',
      'Koordinat pin: $coordinates',
    ];
    return parts.where((part) => part.isNotEmpty).join('\n');
  }
}

/// Lets a buyer place the delivery pin precisely. The region selector used for
/// courier pricing remains separate because carrier quotes use destination IDs.
class DeliveryAddressPicker extends StatefulWidget {
  const DeliveryAddressPicker({
    required this.initialPoint,
    required this.onChanged,
    required this.searchLocations,
    this.addressToLocate = '',
    this.enabled = true,
    super.key,
  });

  final LatLng initialPoint;
  final ValueChanged<DeliveryAddressSelection?> onChanged;
  final Future<List<Map<String, dynamic>>> Function(String query) searchLocations;
  final String addressToLocate;
  final bool enabled;

  @override
  State<DeliveryAddressPicker> createState() => _DeliveryAddressPickerState();
}

class _DeliveryAddressPickerState extends State<DeliveryAddressPicker> {
  final _map = MapController();
  final _search = TextEditingController();
  Timer? _reverseTimer;
  Timer? _externalSearchTimer;
  DateTime? _lastRequest;
  int _locationQueryRevision = 0;
  late LatLng _center = widget.initialPoint;
  String _label = '';
  String _regionQuery = '';
  List<Map<String, dynamic>> _searchResults = const [];
  String? _error;
  bool _loading = false;
  bool _confirmed = false;

  @override
  void didUpdateWidget(covariant DeliveryAddressPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialPoint != widget.initialPoint) {
      _center = widget.initialPoint;
      _label = '';
      _confirmed = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _map.move(_center, 16);
      });
    }
    if (oldWidget.addressToLocate != widget.addressToLocate) {
      _scheduleExternalSearch(widget.addressToLocate);
    }
  }

  Map<String, String> get _headers => kIsWeb
      ? const {}
      : const {'User-Agent': 'GreenLoopMobile/1.0 (delivery address picker)'};

  @override
  void dispose() {
    _reverseTimer?.cancel();
    _externalSearchTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _respectRateLimit() async {
    final previous = _lastRequest;
    if (previous != null) {
      final delay = const Duration(seconds: 1) - DateTime.now().difference(previous);
      if (delay > Duration.zero) await Future<void>.delayed(delay);
    }
    _lastRequest = DateTime.now();
  }

  void _scheduleExternalSearch(String query) {
    _externalSearchTimer?.cancel();
    final revision = ++_locationQueryRevision;
    final cleanQuery = query.trim();
    if (cleanQuery.length < 3) return;
    _externalSearchTimer = Timer(
      const Duration(milliseconds: 700),
      () => _locateExternalAddress(cleanQuery, revision),
    );
  }

  Future<void> _locateExternalAddress(String query, int revision) async {
    if (!mounted || !widget.enabled) return;
    setState(() {
      _loading = true;
      _error = null;
      _searchResults = const [];
    });
    try {
      final rows = await widget.searchLocations(query);
      if (!mounted ||
          revision != _locationQueryRevision ||
          widget.addressToLocate.trim() != query) {
        return;
      }
      if (rows.isEmpty) {
        setState(() => _error = 'Wilayah belum ditemukan di peta. Tambahkan nama kota/provinsi atau geser pin secara manual.');
        return;
      }
      final row = rows.first;
      final point = LatLng(
        double.parse('${row['lat']}'),
        double.parse('${row['lon']}'),
      );
      setState(() {
        _center = point;
        _label = _resultLabel(row);
        _regionQuery = _regionQueryFrom(row);
        _confirmed = false;
        _error = null;
      });
      widget.onChanged(null);
      _map.move(point, 15);
    } catch (error) {
      if (mounted &&
          revision == _locationQueryRevision &&
          widget.addressToLocate.trim() == query) {
        setState(() => _error = _locationErrorMessage(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (!hasGesture || !widget.enabled || _confirmed) return;
    _externalSearchTimer?.cancel();
    _locationQueryRevision++;
    _center = camera.center;
    _confirmed = false;
    _regionQuery = '';
    widget.onChanged(null);
    _reverseTimer?.cancel();
    _reverseTimer = Timer(const Duration(milliseconds: 900), _reverseGeocode);
    if (mounted) setState(() {});
  }

  Future<void> _searchAddress() async {
    _externalSearchTimer?.cancel();
    _locationQueryRevision++;
    final query = _search.text
        .trim()
        .replaceAll(RegExp(r'\bjl\.?\s*', caseSensitive: false), 'jalan ')
        .replaceAll(RegExp(r'[,;]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (query.length < 3) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await widget.searchLocations(query);
      if (rows.isEmpty) {
        if (mounted) {
          setState(() {
            _searchResults = const [];
            _error = 'Alamat tidak ditemukan. Tambahkan nama kota dan provinsi, lalu coba lagi.';
          });
        }
        return;
      }
      if (mounted) {
        setState(() {
          _searchResults = rows;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _locationErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _regionQueryFrom(Map<String, dynamic> row) {
    final address = row['address'];
    if (address is! Map) return _resultLabel(row);
    final parts = <String?>[
      address['city_district']?.toString(),
      address['suburb']?.toString(),
      address['town']?.toString(),
      address['city']?.toString(),
      address['municipality']?.toString(),
      address['county']?.toString(),
      address['state']?.toString(),
    ];
    final uniqueParts = <String>[];
    for (final part in parts) {
      final value = part?.trim() ?? '';
      if (value.isNotEmpty && !uniqueParts.contains(value)) {
        uniqueParts.add(value);
      }
    }
    return uniqueParts.isEmpty
        ? _resultLabel(row)
        : uniqueParts.join(', ');
  }

  String _resultLabel(Map<String, dynamic> row) =>
      '${row['label'] ?? row['display_name'] ?? 'Alamat ditemukan'}';

  String _locationErrorMessage(Object error) => error is ApiException &&
          error.isLoginRedirect
      ? 'Sesi akun tidak dikenali oleh server. Masuk kembali, lalu ulangi pencarian.'
      : 'Pencarian lokasi gagal: $error';

  void _chooseSearchResult(Map<String, dynamic> row) {
    _externalSearchTimer?.cancel();
    _locationQueryRevision++;
    final point = LatLng(
      double.parse('${row['lat']}'),
      double.parse('${row['lon']}'),
    );
    setState(() {
      _center = point;
      _label = _resultLabel(row);
      _regionQuery = _regionQueryFrom(row);
      _searchResults = const [];
      _confirmed = true;
      _error = null;
    });
    _map.move(point, 17);
    widget.onChanged(
      DeliveryAddressSelection(
        point: point,
        label: _label,
        regionQuery: _regionQuery,
      ),
    );
  }

  Future<void> _reverseGeocode() async {
    if (!mounted) return;
    final requestedPoint = _center;
    setState(() => _loading = true);
    try {
      await _respectRateLimit();
      if (!mounted || _center != requestedPoint) return;
      final response = await http.get(
        Uri.https('nominatim.openstreetmap.org', '/reverse', {
          'format': 'jsonv2',
          'zoom': '18',
          'addressdetails': '1',
          'accept-language': 'id',
          'lat': requestedPoint.latitude.toString(),
          'lon': requestedPoint.longitude.toString(),
        }),
        headers: _headers,
      );
      if (response.statusCode != 200) throw const FormatException();
      final row = jsonDecode(response.body) as Map<String, dynamic>;
      if (mounted && _center == requestedPoint) {
        setState(() {
          _label = '${row['display_name'] ?? ''}';
          _regionQuery = _regionQueryFrom(row);
          _error = null;
        });
      }
    } catch (_) {
      if (mounted && _center == requestedPoint) {
        setState(() => _error = 'Nama jalan belum terbaca. Koordinat titik tetap dapat dipakai.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _confirmPoint() {
    _externalSearchTimer?.cancel();
    _locationQueryRevision++;
    setState(() {
      _confirmed = true;
      _error = null;
    });
    widget.onChanged(
      DeliveryAddressSelection(
        point: _center,
        label: _label,
        regionQuery: _regionQuery,
      ),
    );
  }

  void _editPoint() {
    setState(() {
      _confirmed = false;
      _error = null;
    });
    // Require reconfirmation after the user unlocks and changes the pin.
    widget.onChanged(null);
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  enabled: widget.enabled && !_confirmed,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _searchAddress(),
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Cari jalan atau gedung',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: widget.enabled && !_confirmed && !_loading
                    ? _searchAddress
                    : null,
                icon: _loading
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.search),
              ),
            ],
          ),
          if (_searchResults.isNotEmpty) ...[
            const SizedBox(height: 5),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: Column(
                children: _searchResults
                    .map(
                      (row) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(
                          _resultLabel(row),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onTap: () => _chooseSearchResult(row),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 220,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: _center,
                      initialZoom: 16,
                      minZoom: 5,
                      maxZoom: 19,
                      interactionOptions: InteractionOptions(
                        flags: widget.enabled && !_confirmed
                            ? InteractiveFlag.all
                            : InteractiveFlag.none,
                      ),
                      onPositionChanged: _onPositionChanged,
                    ),
                    children: [
                      TileLayer(
                        // The OSM Foundation tile endpoint returns 403 for this
                        // app. ArcGIS tile paths are ordered z/y/x.
                        urlTemplate:
                            'https://services.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
                        userAgentPackageName: 'com.example.greenloop_mobile',
                        // Tile yang batal dimuat saat peta bergeser bisa tersangkut kosong.
                        tileProvider: NetworkTileProvider(
                          abortObsoleteRequests: false,
                        ),
                      ),
                      RichAttributionWidget(
                        attributions: [
                          TextSourceAttribution(
                            'Sources: Esri, DeLorme, HERE, USGS, Intermap, iPC, NRCAN, Esri Japan, METI, Esri China (Hong Kong), Esri (Thailand), MapmyIndia, TomTom',
                          ),
                        ],
                      ),
                    ],
                  ),
                  IgnorePointer(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 30),
                      child: Icon(Icons.location_pin, size: 42, color: GreenLoopColors.forest2),
                    ),
                  ),
                  if (_loading)
                    const Positioned(
                      top: 10,
                      right: 10,
                      child: CircleAvatar(radius: 15, child: Padding(padding: EdgeInsets.all(7), child: CircularProgressIndicator(strokeWidth: 2))),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _label.isEmpty ? 'Geser peta sampai pin tepat di depan alamat.' : _label,
            style: const TextStyle(fontSize: 12, color: GreenLoopColors.muted),
          ),
          // Koordinat hanya berguna selama nama jalannya belum terbaca.
          if (_label.isEmpty)
            Text('Koordinat: ${_center.latitude.toStringAsFixed(6)}, ${_center.longitude.toStringAsFixed(6)}',
              style: const TextStyle(fontSize: 11, color: GreenLoopColors.muted)),
          if (_confirmed)
            const Padding(
              padding: EdgeInsets.only(top: 5),
              child: Text(
                'Titik terkunci. Tekan “Ubah alamat / titik” jika ingin mengeditnya.',
                style: TextStyle(fontSize: 11, color: GreenLoopColors.forest2),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 4),
            Text(_error!, style: const TextStyle(fontSize: 11, color: Colors.deepOrange)),
          ],
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: !widget.enabled
                ? null
                : _confirmed
                ? _editPoint
                : _confirmPoint,
            icon: Icon(
              _confirmed ? Icons.edit_location_alt_outlined : Icons.pin_drop_outlined,
            ),
            label: Text(
              _confirmed ? 'Ubah alamat / titik' : 'Gunakan titik ini',
            ),
          ),
        ],
      );
}
