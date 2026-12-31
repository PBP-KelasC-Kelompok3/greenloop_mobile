import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../shared/format_labels.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../../auth/data/auth_models.dart';
import '../../auth/services/auth_service.dart';
import '../data/courier_location.dart';
import '../data/courier_service.dart';
import 'courier_secondary_pages.dart';
import 'courier_weight_check.dart';

part 'courier_dashboard_sections.dart';
part 'courier_route_sections.dart';
part 'courier_widgets.dart';

const Color _green = GreenLoopColors.forest2;
const Color _darkGreen = GreenLoopColors.forest;
const Color _accent = GreenLoopColors.accent;
const Color _danger = GreenLoopColors.red;
const Color _ink = GreenLoopColors.forest;
const Color _muted = GreenLoopColors.darkGreen;
const Color _page = GreenLoopColors.mint;
const Color _line = Color(0xFFC0CCBB);
const Color _routeGreen = GreenLoopColors.forest2;
const String _outsideDepokNote =
    'Lokasi kurir harus berada di Kota Depok untuk menampilkan posisinya.';

// Mengatur halaman kurir yang ditampilkan di dalam navigasi utama.
enum CourierPageMode { dashboard, route, recap, profile }

class CourierDashboardPage extends StatefulWidget {
  const CourierDashboardPage({
    required this.authService,
    this.mode = CourierPageMode.dashboard,
    this.onOpenRoute,
    this.onOpenHistory,
    super.key,
  });

  final AuthService? authService;
  final CourierPageMode mode;
  final VoidCallback? onOpenRoute;
  final VoidCallback? onOpenHistory;

  @override
  State<CourierDashboardPage> createState() => _CourierDashboardPageState();
}

class _CourierDashboardPageState extends State<CourierDashboardPage> {
  late final CourierService? _service;
  CourierPlan? _plan;
  bool _loading = true;
  bool _saving = false;
  bool _refreshingLocation = false;
  bool _refreshingDashboardWeather = false;
  String? _error;
  Map<String, dynamic>? _dashboard;
  String? _dashboardError;
  DateTime? _dashboardLoadedAt;
  String _dashboardRange = '365';
  StreamSubscription<Position>? _positionSubscription;
  Position? _lastRoutePosition;
  DateTime? _lastRouteFetchAt;
  String? _locationNote;
  bool _locationDeniedForever = false;
  int? _selectedDirectionIndex;
  final MapController _routeMapController = MapController();
  final Map<int, TextEditingController> _weightInputs = {};

  // State pusat untuk data rute, lokasi aktif, dan aksi pickup.
  @override
  void initState() {
    super.initState();
    final api = widget.authService?.apiClient;
    final courierProfile = widget.authService?.currentUser?.courierProfile;
    _service = api == null
        ? null
        : CourierService(api, courierProfile, authService: widget.authService);
    if (widget.mode == CourierPageMode.dashboard ||
        widget.mode == CourierPageMode.route) {
      _load();
    }
    if (widget.mode == CourierPageMode.dashboard) {
      _loadDashboard();
    }
  }

  // Hentikan stream lokasi dan lepas controller saat halaman ditutup.
  @override
  void dispose() {
    _positionSubscription?.cancel();
    for (final controller in _weightInputs.values) {
      controller.dispose();
    }
    super.dispose();
  }

  // Perbarui rute setelah kurir berpindah cukup jauh atau cukup lama.
  Future<void> _onRoutePosition(Position devicePosition) async {
    if (_service == null || !mounted) return;
    final position = courierDisplayPosition(devicePosition);
    final previous = _lastRoutePosition;
    final insideDepok = _isInsideDepok(position.latitude, position.longitude);
    final previousInsideDepok =
        previous != null &&
        _isInsideDepok(previous.latitude, previous.longitude);
    _lastRoutePosition = position;
    setState(() {
      _locationNote = insideDepok ? null : _outsideDepokNote;
    });
    final elapsed = _lastRouteFetchAt == null
        ? const Duration(days: 1)
        : DateTime.now().difference(_lastRouteFetchAt!);
    final moved = previous == null
        ? double.infinity
        : Geolocator.distanceBetween(
            previous.latitude,
            previous.longitude,
            position.latitude,
            position.longitude,
          );
    if (previous != null &&
        previousInsideDepok == insideDepok &&
        (moved <= 150 || elapsed <= const Duration(seconds: 20))) {
      return;
    }
    _lastRouteFetchAt = DateTime.now();
    try {
      final plan = await _service.fetchPlan(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (mounted) {
        setState(() {
          if (_plan?.targetId != plan.targetId) {
            _selectedDirectionIndex = null;
          }
          _plan = plan;
          _locationNote =
              plan.locationNote ?? (insideDepok ? null : _outsideDepokNote);
          _error = null;
        });
      }
    } catch (error) {
      if (error is ApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        final message = await _service.userFacingError(error);
        if (mounted) setState(() => _error = message);
      }
      // Keep the last valid route visible when the network briefly drops.
    }
  }

  // Ambil statistik terpisah agar gangguan rekap tidak memutus data rute.
  Future<void> _loadDashboard() async {
    if (_service == null) return;
    if (_dashboardError != null) setState(() => _dashboardError = null);
    try {
      final data = await _service.fetchDashboard(range: _dashboardRange);
      if (mounted) {
        setState(() {
          _dashboard = data;
          _dashboardLoadedAt = DateTime.now();
        });
      }
    } catch (error) {
      // Dashboard route stats remain available if analytics are temporarily offline.
      if (mounted) {
        setState(() => _dashboardError = 'Statistik belum dapat dimuat.');
      }
      if (error is ApiException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        final message = await _service.userFacingError(error);
        if (mounted) setState(() => _error = message);
      }
    }
  }

  static const _planTimeout = Duration(seconds: 90);

  // Muat plan awal dan bedakan error API dari gangguan koneksi umum.
  Future<void> _load() async {
    if (_service == null) {
      setState(() {
        _loading = false;
        _error = 'Sesi login Kurir tidak tersedia. Silakan masuk ulang.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final plan = await _service.fetchPlan().timeout(_planTimeout);
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _locationNote = plan.locationNote;
        _loading = false;
      });
      // The role shell rebuilds this page when the courier returns to the
      // Route tab, so the in-memory GPS position from the previous visit is
      // gone. Read it again after the route data is ready to restore distance
      // and proximity verification without requiring a manual map refresh.
      if (widget.mode == CourierPageMode.route) {
        unawaited(_refreshFromLocation(automatic: true));
      } else if (widget.mode == CourierPageMode.dashboard) {
        unawaited(_refreshWeatherForCurrentLocation());
      }
    } on ApiException catch (error) {
      final message = await _service.userFacingError(error);
      if (!mounted) return;
      setState(() {
        _error = message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Data rute gagal dimuat. Periksa koneksi ke server.';
        _loading = false;
      });
    }
  }

  // Ambil cuaca dashboard berdasarkan GPS terkini; kegagalan memakai cuaca default server.
  Future<void> _refreshWeatherForCurrentLocation() async {
    if (_service == null || _refreshingDashboardWeather) return;
    _refreshingDashboardWeather = true;
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          !await Geolocator.isLocationServiceEnabled()) {
        return;
      }
      final position = courierDisplayPosition(
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 12),
          ),
        ),
      );
      final plan = await _service.fetchPlan(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (mounted) setState(() => _plan = plan);
    } catch (_) {
      // Keep the server's default weather card when GPS or the request fails.
    } finally {
      _refreshingDashboardWeather = false;
    }
  }

  // Minta izin lokasi, ambil posisi terbaru, lalu hitung ulang rute.
  // Saat berjalan otomatis, kendala izin cukup ditulis di kartu halaman rute.
  Future<void> _refreshFromLocation({bool automatic = false}) async {
    if (_refreshingLocation) return;
    if (_service == null) {
      _message('Layanan kurir belum tersedia. Coba buka ulang halaman rute.');
      return;
    }
    setState(() => _refreshingLocation = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        final blockedForever = permission == LocationPermission.deniedForever;
        if (mounted) {
          setState(() {
            _locationDeniedForever = blockedForever;
            _locationNote = blockedForever
                ? 'Izin lokasi diblokir. Aktifkan izin lokasi untuk GreenLoop di pengaturan perangkat atau browser.'
                : 'Izin lokasi diperlukan untuk menghitung ulang rute.';
          });
        }
        if (automatic) return;
        if (blockedForever || kIsWeb) {
          _showLocationSettingsPrompt();
        } else {
          _message('Izin lokasi diperlukan untuk menghitung ulang rute.');
        }
        return;
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        const note =
            'Aktifkan layanan lokasi perangkat untuk menghitung ulang rute.';
        if (mounted) setState(() => _locationNote = note);
        if (!automatic) _message(note);
        return;
      }
      if (mounted) setState(() => _locationDeniedForever = false);
      final position = courierDisplayPosition(
        await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 20),
          ),
        ),
      );
      _positionSubscription ??= Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 150,
        ),
      ).listen(_onRoutePosition);
      final insideDepok = _isInsideDepok(position.latitude, position.longitude);
      _lastRoutePosition = position;
      _lastRouteFetchAt = DateTime.now();
      if (mounted) {
        setState(() {
          _locationNote = insideDepok ? null : _outsideDepokNote;
        });
        if (insideDepok) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            try {
              _routeMapController.move(
                LatLng(position.latitude, position.longitude),
                14,
              );
            } catch (_) {
              // Map controller can still be attaching on the first frame.
            }
          });
        }
      }

      final updatedPlan = await _service.fetchPlan(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (mounted) {
        setState(() {
          _plan = updatedPlan;
          _locationNote =
              updatedPlan.locationNote ??
              (insideDepok ? null : _outsideDepokNote);
          _error = null;
        });
        if (insideDepok) _fitRouteToPosition(updatedPlan, position);
      }
    } on ApiException catch (error) {
      final message = await _service.userFacingError(error);
      if (mounted && !automatic) _message(message);
    } catch (error) {
      if (mounted && !automatic) {
        _message('Lokasi/rute gagal diperbarui: $error');
      }
    } finally {
      if (mounted) setState(() => _refreshingLocation = false);
    }
  }

  // Tampilkan posisi kurir dan titik mitra sekaligus, walau jaraknya jauh.
  void _fitRouteToPosition(CourierPlan plan, Position position) {
    final points = <LatLng>[
      LatLng(position.latitude, position.longitude),
      for (final stop in plan.stops)
        if (!stop.isDone && stop.latitude != null && stop.longitude != null)
          LatLng(stop.latitude!, stop.longitude!),
    ];
    if (points.length < 2) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _routeMapController.fitCamera(
          CameraFit.coordinates(
            coordinates: points,
            // Sisakan ruang untuk kartu jarak di atas dan petunjuk di bawah.
            padding: const EdgeInsets.fromLTRB(40, 80, 40, 130),
            maxZoom: 16,
          ),
        );
      } catch (_) {
        // Map controller can still be attaching on the first frame.
      }
    });
  }

  bool _isInsideDepok(double latitude, double longitude) {
    final points = _plan?.boundary ?? const <List<double>>[];
    // Server tidak mengirim batas selama mode demo: kurir boleh di mana saja.
    if (points.isEmpty && _plan?.demoMode == true) return true;
    if (points.length < 3) return false;
    var inside = false;
    for (var i = 0, j = points.length - 1; i < points.length; j = i++) {
      final current = points[i];
      final previous = points[j];
      if (current.length < 2 || previous.length < 2) continue;
      final crosses =
          (current[1] > longitude) != (previous[1] > longitude) &&
          latitude <
              (previous[0] - current[0]) *
                      (longitude - current[1]) /
                      (previous[1] - current[1]) +
                  current[0];
      if (crosses) inside = !inside;
    }
    return inside;
  }

  // Beri jalan pintas ke pengaturan jika izin lokasi ditolak permanen.
  void _showLocationSettingsPrompt() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text(
            'Izin lokasi diblokir. Aktifkan dari pengaturan.',
          ),
          // Tanpa ini pesan bertombol menetap dan ikut ke halaman lain.
          persist: false,
          action: SnackBarAction(
            label: kIsWeb ? 'Info' : 'Pengaturan',
            onPressed: _openLocationSettings,
          ),
        ),
      );
  }

  // Web membuka instruksi izin browser; perangkat membuka pengaturan aplikasi.
  Future<void> _openLocationSettings() async {
    if (kIsWeb) {
      _message(
        'Klik ikon izin situs di browser, lalu izinkan Lokasi untuk localhost.',
      );
      return;
    }
    try {
      final opened = await Geolocator.openAppSettings();
      if (!opened && mounted) {
        _message(
          'Buka Pengaturan perangkat > Aplikasi > GreenLoop > Izin > Lokasi.',
        );
      }
    } catch (_) {
      if (mounted) {
        _message(
          'Buka Pengaturan perangkat > Aplikasi > GreenLoop > Izin > Lokasi.',
        );
      }
    }
  }

  // Simpan perubahan status bertugas ke server.
  Future<void> _changeDuty(bool value) async {
    if (_service == null || _saving) return;
    setState(() => _saving = true);
    try {
      final plan = await _service.setDuty(
        value,
        latitude: _lastRoutePosition?.latitude,
        longitude: _lastRoutePosition?.longitude,
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _saving = false;
      });
      _message(
        value
            ? 'Status aktif. Sistem akan menugaskan penjemputan yang sesuai.'
            : 'Status bertugas dinonaktifkan.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message('Status bertugas gagal diperbarui. Coba lagi.');
    }
  }

  // Tandai perjalanan menuju mitra sebagai dimulai.
  Future<void> _startPickup(CourierStop stop) async {
    if (_service == null || _saving) return;
    setState(() => _saving = true);
    try {
      final plan = await _service.startPickup(
        stop.id,
        latitude: _lastRoutePosition?.latitude,
        longitude: _lastRoutePosition?.longitude,
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _saving = false;
      });
      _message('Perjalanan ke ${stop.name} dimulai.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message(error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message('Penjemputan gagal dimulai. Periksa koneksi lalu coba lagi.');
    }
  }

  // Saat masih ada tugas berjalan, tanya dulu sebelum menambah tugas baru.
  Future<void> _takeDemoPickup({required bool confirm}) async {
    if (_service == null || _saving) return;
    if (confirm) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ambil penjemputan lain?'),
          content: const Text(
            'Rutemu masih punya penjemputan yang belum selesai. '
            'Penjemputan baru akan ditambahkan ke rute.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ambil'),
            ),
          ],
        ),
      );
      if (accepted != true || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      final plan = await _service.takeDemoPickup();
      if (!mounted) return;
      setState(() => _plan = plan);
      _message('Penjemputan demo masuk ke rutemu.');
    } on ApiException catch (error) {
      if (mounted) _message(error.message);
    } catch (_) {
      if (mounted) _message('Gagal mengambil penjemputan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Validasi berat dan lokasi sebelum mengirim penyelesaian pickup.
  Future<void> _finishPickup(CourierStop stop, {String? weightInput}) async {
    final weight =
        weightInput ??
        await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => CourierFinishPickupPage(stop: stop),
          ),
        );
    if (!mounted || weight == null) return;
    final parsedWeight = double.tryParse(weight.replaceAll(',', '.'));
    if (parsedWeight == null || parsedWeight < 0.1 || parsedWeight > 5000) {
      _message('Masukkan berat aktual antara 0,1 sampai 5.000 kg.');
      return;
    }
    if (!await confirmPickupWeight(
          context,
          weight: parsedWeight,
          estimate: stop.estimatedKg.toDouble(),
        ) ||
        !mounted) {
      return;
    }

    setState(() => _saving = true);
    try {
      var position = _lastRoutePosition;
      // Pickup demo tidak perlu verifikasi lokasi.
      if (!stop.isDemo) {
        if (!await Geolocator.isLocationServiceEnabled()) {
          throw Exception('Aktifkan layanan lokasi perangkat lalu coba lagi.');
        }
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.deniedForever) {
          if (mounted) {
            setState(() {
              _saving = false;
              _locationDeniedForever = true;
            });
            _showLocationSettingsPrompt();
          }
          return;
        }
        if (permission == LocationPermission.denied) {
          throw Exception(
            'Izin lokasi diperlukan untuk memverifikasi kamu berada di titik mitra.',
          );
        }
        final cachedPosition = _lastRoutePosition;
        final cachedAt = _lastRouteFetchAt;
        position =
            cachedPosition != null &&
                !isDepokPlaceholder(cachedPosition) &&
                cachedAt != null &&
                DateTime.now().difference(cachedAt) <=
                    const Duration(seconds: 60)
            ? cachedPosition
            : await Geolocator.getCurrentPosition(
                locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.high,
                  timeLimit: Duration(seconds: 25),
                ),
              );
      }
      final plan = await _service!.finishPickup(
        id: stop.id,
        weightKg: weight.replaceAll(',', '.'),
        latitude: position?.latitude,
        longitude: position?.longitude,
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _saving = false;
      });
      _message(
        'Penjemputan ${stop.code} selesai. Berat aktual dan poin sudah dicatat.',
      );
      _loadDashboard();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message(error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _message(error.toString().replaceFirst('Exception: ', ''));
    }
  }

  // Hindari setState setelah widget dilepas dari tree.
  void _update(VoidCallback callback) {
    if (mounted) setState(callback);
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // Pilih halaman turunan sesuai mode sebelum menyusun shell dashboard.
  @override
  Widget build(BuildContext context) {
    if (_service != null && widget.mode == CourierPageMode.recap) {
      return CourierRecapPage(service: _service);
    }
    if (_service != null &&
        widget.mode == CourierPageMode.profile &&
        widget.authService != null) {
      return CourierProfilePage(
        service: _service,
        authService: widget.authService!,
      );
    }
    final currentUser = widget.authService?.currentUser;
    final stops = _plan?.stops ?? const <CourierStop>[];
    final completed = stops.where((stop) => stop.isDone).toList();
    final active = stops.where((stop) => !stop.isDone).toList();
    final estimated = stops.fold<double>(
      0,
      (sum, stop) => sum + stop.estimatedKg,
    );
    final weighed = completed.fold<double>(
      0,
      (sum, stop) => sum + (stop.actualKg ?? 0),
    );

    return Scaffold(
      backgroundColor: _page,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: double.infinity),
            child: RefreshIndicator(
              color: _green,
              onRefresh: () => Future.wait([
                _load(),
                if (widget.mode == CourierPageMode.dashboard) _loadDashboard(),
              ]),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
                children: [
                  _heading(currentUser, _plan),
                  const SizedBox(height: 15),
                  if (_error != null) _errorCard(_error!),
                  if (_loading && _plan == null)
                    const _SlowLoading()
                  else if (_plan != null) ...[
                    if (widget.mode == CourierPageMode.route) _dutyCard(_plan!),
                    if (widget.mode == CourierPageMode.dashboard) ...[
                      if (_plan!.weather case final weather?) ...[
                        const SizedBox(height: 10),
                        _weatherCard(weather),
                      ],
                      const SizedBox(height: 12),
                      _stats(
                        stops.length,
                        completed.length,
                        estimated,
                        weighed,
                      ),
                      const SizedBox(height: 18),
                      if (_dashboard != null)
                        _analyticsSection(_dashboard!)
                      else
                        _analyticsPlaceholder(),
                      const SizedBox(height: 18),
                      _routePreview(_plan!, stops, completed.length),
                      if (_dashboard?['summary'] is List) ...[
                        const SizedBox(height: 18),
                        _performanceSummary(
                          (_dashboard!['summary'] as List)
                              .whereType<Map>()
                              .toList(),
                        ),
                      ],
                    ] else if (widget.mode == CourierPageMode.route) ...[
                      const SizedBox(height: 17),
                      if (_locationNote?.isNotEmpty == true)
                        Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF2DC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _locationNote!,
                                style: const TextStyle(
                                  color: Color(0xFF805A17),
                                  fontSize: 11,
                                ),
                              ),
                              if (_locationDeniedForever || kIsWeb)
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton.icon(
                                    onPressed: _openLocationSettings,
                                    icon: const Icon(Icons.settings_outlined),
                                    label: Text(
                                      kIsWeb ? 'Izin browser' : 'Pengaturan',
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      if (_plan!.targetId != null ||
                          _plan!.geometry.isNotEmpty ||
                          _plan!.boundary.isNotEmpty ||
                          _plan!.stops.any(
                            (stop) =>
                                stop.latitude != null && stop.longitude != null,
                          )) ...[
                        _routeMap(_plan!),
                        const SizedBox(height: 10),
                      ],
                      if (stops.isNotEmpty) ...[
                        _pickupOrder(stops),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 9),
                      if (stops.isEmpty)
                        _emptyCard(
                          'Rute belum tersedia',
                          'Tugas akan muncul setelah ada penjemputan yang disetujui admin dan dialokasikan kepadamu.',
                        )
                      else if (active.isEmpty)
                        _emptyCard(
                          'Semua penjemputan selesai',
                          'Semua titik penjemputan pada rute hari ini sudah selesai.',
                        )
                      else
                        _routeStopCard(
                          active.first,
                          stops.indexOf(active.first),
                          stops.length,
                        ),
                      if (stops.isNotEmpty && _plan!.directions.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _fullDirections(_plan!),
                      ],
                      if (_plan!.demoMode && _plan!.isApproved) ...[
                        // Jauh dari tombol Selesaikan supaya tidak salah tekan.
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: OutlinedButton.icon(
                            onPressed: _saving
                                ? null
                                : () => _takeDemoPickup(
                                    confirm: active.isNotEmpty,
                                  ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _green,
                              side: const BorderSide(color: _green),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Ambil Penjemputan (Mode Demo)'),
                          ),
                        ),
                      ],
                    ] else ...[
                      const SizedBox(height: 17),
                      _sectionTitle(
                        'Rekap Penjemputan',
                        subtitle: '${completed.length} selesai hari ini',
                      ),
                      const SizedBox(height: 9),
                      if (completed.isEmpty)
                        _emptyCard(
                          'Belum ada penjemputan selesai',
                          'Berat aktual dan Waste Points akan tercatat setelah proses penjemputan diselesaikan.',
                        )
                      else
                        for (final stop in completed) ...[
                          _completedCard(stop),
                          const SizedBox(height: 9),
                        ],
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _kg(double value) => decimalLabel(value);
}
