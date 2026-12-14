import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import 'widgets/map_tiles.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/vehicle.dart';
import '../../data/models/report_models.dart';
import '../../providers/core_providers.dart';
import '../../providers/fleet_provider.dart';
import '../../providers/auth_provider.dart';
import '../../shared/widgets/app_states.dart';
import '../../core/utils/share_helper.dart';
import 'providers/live_map_providers.dart';
import 'widgets/stoppage_detail_card.dart';
import 'widgets/vehicle_peek_sheet.dart';
import 'widgets/universal_live_map.dart';
import 'widgets/google_live_map.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

/// Full-screen live fleet map, rendered with OpenStreetMap tiles via
/// flutter_map (the Flutter port of Leaflet).
///
/// Why this beats the previous Google Maps implementation:
///  * no API key, no billing account, no per-map-load quota
///  * markers are Flutter widgets → real rotation, themed colours, and
///    animation without rasterising a bitmap per unique state
///  * clustering is handled by a maintained package rather than my own
///    hand-rolled grid, and it animates on zoom
class LiveMapScreen extends ConsumerStatefulWidget {
  const LiveMapScreen({this.focusVehicleId, this.showTrail = false, super.key});

  final String? focusVehicleId;
  final bool showTrail;

  @override
  ConsumerState<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends ConsumerState<LiveMapScreen>
    with TickerProviderStateMixin {
  final MapController _map = MapController();
  final GoogleLiveMapController _googleMap = GoogleLiveMapController();

  bool get _useGoogleMap => false;

  String? _selectedId;
  String? _followingId;
  String? _pendingFocusId;
  MapStyle _style = MapStyle.google;
  bool _mapReady = false;
  bool _userInteracting = false;
  bool _isFollowPaused = false;
  bool _isHistoryMode = false;
  bool _isShowingOverallTrip = false;
  bool _showTodayHistoryRoute = false;
  final ValueNotifier<double> _sheetExtentNotifier = ValueNotifier(0.32);
  AnimationController? _recenterAnimController;
  Timer? _liveClockTimer;
  DateTime _now = DateTime.now();

  /// India-centred default until the first fix arrives.
  static const LatLng _fallbackCenter = LatLng(17.385, 78.4867);

  void _setFollowingId(String? id) {
    if (!mounted) return;
    void apply() {
      if (!mounted) return;
      setState(() {
        _followingId = id;
        _isFollowPaused = false;
        _isHistoryMode =
            false; // Reset to Live mode when selecting/following vehicle
      });
      try {
        ref.read(activeFollowingVehicleIdProvider.notifier).state = id;
      } catch (_) {}
    }

    final WidgetsBinding binding = WidgetsBinding.instance;
    if (binding.buildOwner?.debugBuilding == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  void _recenterFollow() {
    if (!mounted || _followingId == null) return;
    final vehicles = ref.read(fleetProvider).vehicles;
    final target = vehicles.cast<Vehicle?>().firstWhere(
          (v) => v?.id == _followingId,
          orElse: () => null,
        );
    if (target != null && target.hasLocation) {
      setState(() => _isFollowPaused = false);
      final double currentZoom = _map.camera.zoom;
      final double targetZoom = currentZoom < 14.0 ? 15.5 : currentZoom;
      _animatedMapMove(LatLng(target.latitude!, target.longitude!), targetZoom);
    }
  }

  void _animatedMapMove(LatLng destLocation, double destZoom) {
    if (!_mapReady) return;
    _recenterAnimController?.stop();
    _recenterAnimController?.dispose();

    final camera = _map.camera;
    final latTween = Tween<double>(
        begin: camera.center.latitude, end: destLocation.latitude);
    final lngTween = Tween<double>(
        begin: camera.center.longitude, end: destLocation.longitude);
    final zoomTween = Tween<double>(begin: camera.zoom, end: destZoom);

    final controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _recenterAnimController = controller;
    final animation =
        CurvedAnimation(parent: controller, curve: Curves.easeInOutCubic);

    controller.addListener(() {
      _map.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (_recenterAnimController == controller) {
          _recenterAnimController = null;
        }
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _handleBack() {
    debugPrint(
        '[LiveMapScreen] _handleBack: canPop=${context.canPop()}, focus=${widget.focusVehicleId}, following=$_followingId');
    if (mounted) {
      setState(() {
        _followingId = null;
        _selectedId = null;
        _pendingFocusId = null;
        _isFollowPaused = false;
      });
    } else {
      _followingId = null;
      _selectedId = null;
      _pendingFocusId = null;
      _isFollowPaused = false;
    }
    try {
      ref.read(activeFollowingVehicleIdProvider.notifier).state = null;
    } catch (_) {}

    if (context.canPop()) {
      debugPrint('[LiveMapScreen] popping context');
      context.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      debugPrint('[LiveMapScreen] popping Navigator');
      Navigator.of(context).pop();
      return;
    }

    if (widget.focusVehicleId != null && widget.focusVehicleId!.isNotEmpty) {
      debugPrint('[LiveMapScreen] navigating to /dashboard');
      context.go('/dashboard');
      return;
    }

    debugPrint('[LiveMapScreen] fallback to /dashboard');
    context.go('/dashboard');
  }

  void _toggleHistoryMode(bool history) {
    final String activeId = _selectedId ?? _followingId ?? '';
    if (history && activeId.isNotEmpty) {
      context.push('/vehicle/$activeId?tab=history');
    } else {
      setState(() {
        _isHistoryMode = false;
      });
      final List<Vehicle> vehicles = ref.read(fleetProvider).vehicles;
      final Vehicle? v = vehicles
          .cast<Vehicle?>()
          .firstWhere((v) => v?.id == activeId, orElse: () => null);
      if (v != null && v.hasLocation && _mapReady) {
        _move(LatLng(v.latitude!, v.longitude!), zoom: 14.5);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedId = widget.focusVehicleId;
    _followingId = widget.focusVehicleId;
    _pendingFocusId = widget.focusVehicleId;
    _style = MapStyleX.fromKey(ref.read(secureStoreProvider).mapType);
    _liveClockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(activeFollowingVehicleIdProvider.notifier).state =
            widget.focusVehicleId;
      }
    });
  }

  @override
  void dispose() {
    _liveClockTimer?.cancel();
    _recenterAnimController?.dispose();
    _sheetExtentNotifier.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(LiveMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusVehicleId != null &&
        (widget.focusVehicleId != oldWidget.focusVehicleId ||
            _followingId != widget.focusVehicleId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusVehicle(widget.focusVehicleId);
      });
    }
  }

  // ── Camera ───────────────────────────────────────────────────────

  void _move(LatLng target, {double? zoom}) {
    if (!_mapReady) return;
    try {
      if (_useGoogleMap) {
        _googleMap.move(target, zoom: zoom);
      } else {
        _map.move(target, zoom ?? _map.camera.zoom);
      }
    } catch (_) {}
  }

  void _focusVehicle(String? vehicleId, {double zoom = 14.0}) {
    if (vehicleId == null || vehicleId.isEmpty || !mounted) return;
    _pendingFocusId = vehicleId;

    final List<Vehicle> vehicles = ref.read(fleetProvider).vehicles;
    final Vehicle? target = vehicles.cast<Vehicle?>().firstWhere(
          (Vehicle? v) => v?.id == vehicleId,
          orElse: () => null,
        );

    if (target != null) {
      _pendingFocusId = null;
      void apply() {
        if (!mounted) return;
        _setFollowingId(target.id);
        setState(() {
          _selectedId = target.id;
        });
      }

      final WidgetsBinding binding = WidgetsBinding.instance;
      if (binding.buildOwner?.debugBuilding == true) {
        WidgetsBinding.instance.addPostFrameCallback((_) => apply());
      } else {
        apply();
      }

      if (target.hasLocation && _mapReady) {
        _move(LatLng(target.latitude!, target.longitude!), zoom: zoom);
      }
    }
  }

  void _fitAll(List<Vehicle> vehicles) {
    final List<Vehicle> located =
        vehicles.where((Vehicle v) => v.hasLocation).toList();
    if (located.isEmpty || !_mapReady) return;

    _setFollowingId(null);

    if (located.length == 1) {
      _setFollowingId(located.first.id);
      _move(
        LatLng(located.first.latitude!, located.first.longitude!),
        zoom: 14.0,
      );
      return;
    }

    if (_useGoogleMap) {
      _googleMap.fitBounds(
        located.map((Vehicle v) => LatLng(v.latitude!, v.longitude!)).toList(),
      );
    } else {
      _map.fitCamera(CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(located
            .map((Vehicle v) => LatLng(v.latitude!, v.longitude!))
            .toList()),
        // Room for the header and for the name boxes under each bubble
        padding: const EdgeInsets.fromLTRB(100, 130, 100, 130),
        maxZoom: 16,
      ));
    }
  }

  void _fitRoute(String? vehicleId) {
    if (vehicleId == null || !_mapReady) return;
    final asyncData = ref.read(vehicleDailyHistoryProvider(vehicleId));
    asyncData.whenData((data) {
      final List<LatLng> points =
          data.route.where((p) => p.isValid).map((p) => p.latLng).toList();
      if (points.isNotEmpty) {
        if (_useGoogleMap) {
          _googleMap.fitBounds(points);
        } else {
          _map.fitCamera(CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.all(20.0),
          ));
        }
      }
    });
  }

  void _selectVehicle(Vehicle v) {
    unawaited(HapticFeedback.selectionClick());
    _setFollowingId(v.id);
    setState(() => _selectedId = v.id);
    _move(LatLng(v.latitude!, v.longitude!), zoom: 14.0);
  }

  void _showStoppageCard(ReportRow stoppage, int stopNumber) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent, // Don't dim the map!
      builder: (BuildContext ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        alignment: Alignment.centerLeft, // Float on the left side
        insetPadding:
            const EdgeInsets.only(left: 24, right: 24, top: 100, bottom: 100),
        child: PointerInterceptor(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 350),
            child: StoppageDetailCard(
              stoppage: stoppage,
              stopNumber: stopNumber,
            ),
          ),
        ),
      ),
    );
  }

  void _showMapStylePicker() {
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext ctx) {
        final ThemeData theme = Theme.of(context);
        const List<MapStyle> styles = <MapStyle>[
          MapStyle.google,
          MapStyle.satellite,
          MapStyle.terrain,
        ];
        return Dialog(
          backgroundColor: theme.colorScheme.surface,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 8,
          child: PointerInterceptor(
            child: Container(
              width: 320,
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Map Type',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        onPressed: () => Navigator.pop(ctx),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Three equal choices side by side
                  Row(
                    children: <Widget>[
                      for (final MapStyle s in styles) ...<Widget>[
                        if (s != styles.first) const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                        Navigator.pop(ctx);
                        setState(() {
                          _style = s;
                        });
                        await ref.read(secureStoreProvider).setMapType(s.name);
                      },
                            child: Container(
                              height: 88,
                              decoration: BoxDecoration(
                                color: s == _style
                                    ? const Color(0xFF0F172A)
                                    : theme.colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.black54),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(
                                    s.icon,
                                    size: 28,
                                    color: s == _style
                                        ? Colors.white
                                        : theme.colorScheme.onSurface,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    switch (s) {
                                      MapStyle.satellite => 'Satellite',
                                      MapStyle.terrain => 'Terrain',
                                      _ => 'Google',
                                    },
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: s == _style
                                          ? Colors.white
                                          : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final FleetState fleet = ref.watch(fleetProvider);
    final List<Vehicle> vehicles = fleet.vehicles;
    final String? userKey = ref.read(authProvider).user?.apiKey;
    final String apiKey = (userKey != null && userKey.isNotEmpty)
        ? userKey
        : AppConfig.googleMapsApiKey;

    // The map is preloaded before a group is chosen (and maybe before the
    // vehicles arrive), so fit it again when either of those changes.
    void refit() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.focusVehicleId != null) return;
        final String? group = ref.read(fleetGroupFilterProvider);
        final List<Vehicle> all = ref.read(fleetProvider).vehicles;
        _fitAll(group == null || group.isEmpty || group == 'all'
            ? all
            : all.where((Vehicle v) => v.belongsToGroup(group)).toList());
      });
    }

    ref.listen<String?>(fleetGroupFilterProvider, (String? before, String? after) {
      if (before != after) refit();
    });
    ref.listen<FleetState>(fleetProvider, (FleetState? before, FleetState after) {
      if ((before?.vehicles.isEmpty ?? true) && after.vehicles.isNotEmpty) {
        refit();
      }
    });

    // Follow mode — recentre as new frames arrive, unless the user is panning.
    ref.listen<FleetState>(fleetProvider, (FleetState? _, FleetState next) {
      if (!mounted) return;
      if (_pendingFocusId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _focusVehicle(_pendingFocusId);
        });
      }

      if (_followingId == null || _userInteracting || !_mapReady) return;
      // When using UniversalLiveMap, smooth in-flight camera following is handled
      // by UniversalLiveMap._onVisualPosUpdate to avoid camera stutter / jerking.
      if (_useGoogleMap) {
        for (final Vehicle v in next.vehicles) {
          if (v.id == _followingId && v.hasLocation) {
            _move(LatLng(v.latitude!, v.longitude!));
            break;
          }
        }
      }
    });

    final int located = vehicles.where((v) => v.hasLocation).length;

    final Vehicle? following = _followingId == null
        ? null
        : vehicles.cast<Vehicle?>().firstWhere(
              (Vehicle? v) => v?.id == _followingId,
              orElse: () => null,
            );

    final String activeId = _selectedId ?? _followingId ?? '';
    final AsyncValue<VehicleDailyData> dailyDataAsync =
        ref.watch(vehicleDailyHistoryProvider(activeId));

    // If focusVehicleId is passed (e.g. Live Tracking from Vehicle Detail),
    // show only that specific vehicle. Otherwise respect group filter if active.
    final String? groupFilter = ref.watch(fleetGroupFilterProvider);
    final List<Vehicle> visibleVehicles =
        widget.focusVehicleId != null && widget.focusVehicleId!.isNotEmpty
            ? vehicles.where((v) => v.id == widget.focusVehicleId).toList()
            : (groupFilter != null && groupFilter.isNotEmpty && groupFilter != 'all')
                ? vehicles.where((v) => v.belongsToGroup(groupFilter)).toList()
                : vehicles;

    final Vehicle? targetVehicle =
        (widget.focusVehicleId != null && widget.focusVehicleId!.isNotEmpty)
            ? vehicles.cast<Vehicle?>().firstWhere(
                  (v) => v?.id == widget.focusVehicleId,
                  orElse: () => null,
                )
            : (_followingId != null
                ? vehicles.cast<Vehicle?>().firstWhere(
                      (v) => v?.id == _followingId,
                      orElse: () => null,
                    )
                : (vehicles.isNotEmpty ? vehicles.first : null));

    final LatLng effectiveFallbackCenter =
        (targetVehicle != null && targetVehicle.hasLocation)
            ? LatLng(targetVehicle.latitude!, targetVehicle.longitude!)
            : _fallbackCenter;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _handleBack();
        });
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        body: Stack(
          children: <Widget>[
            Positioned.fill(
              child: _useGoogleMap
                  ? GoogleLiveMap(
                      controller: _googleMap,
                      vehicles: visibleVehicles,
                      style: _style,
                      fallbackCenter: effectiveFallbackCenter,
                      selectedId: _selectedId,
                      followingId: _followingId,
                      pendingFocusId: _pendingFocusId,
                      onMapReady: () {
                        if (!mounted) return;
                        void initMap() {
                          if (!mounted) return;
                          setState(() => _mapReady = true);
                          if (widget.focusVehicleId != null) {
                            _focusVehicle(widget.focusVehicleId);
                          } else if (_pendingFocusId != null) {
                            _focusVehicle(_pendingFocusId);
                          } else {
                            _fitAll(visibleVehicles);
                          }
                        }

                        final WidgetsBinding binding = WidgetsBinding.instance;
                        if (binding.buildOwner?.debugBuilding == true) {
                          WidgetsBinding.instance
                              .addPostFrameCallback((_) => initMap());
                        } else {
                          initMap();
                        }
                      },
                      onUserInteracting: (interacting) {
                        _userInteracting = interacting;
                        if (interacting && _followingId != null) {
                          _setFollowingId(null);
                        }
                      },
                      onTapMap: () {
                        if (_selectedId != null) {
                          setState(() => _selectedId = null);
                        }
                      },
                      onSelectVehicle: _selectVehicle,
                      route: dailyDataAsync.valueOrNull?.route ?? [],
                      stoppages: dailyDataAsync.valueOrNull?.stoppages ?? [],
                      showTrail: _showTodayHistoryRoute,
                      onTapStoppage: _showStoppageCard,
                    )
                  : UniversalLiveMap(
                      mapController: _map,
                      vehicles: visibleVehicles,
                      style: _style,
                      apiKey: apiKey,
                      fallbackCenter: effectiveFallbackCenter,
                      selectedId: _selectedId,
                      followingId: _followingId,
                      pendingFocusId: _pendingFocusId,
                      onMapReady: () {
                        if (!mounted) return;
                        void initMap() {
                          if (!mounted) return;
                          setState(() => _mapReady = true);
                          if (widget.focusVehicleId != null) {
                            _focusVehicle(widget.focusVehicleId);
                          } else if (_pendingFocusId != null) {
                            _focusVehicle(_pendingFocusId);
                          } else {
                            _fitAll(visibleVehicles);
                          }
                        }

                        final WidgetsBinding binding = WidgetsBinding.instance;
                        if (binding.buildOwner?.debugBuilding == true) {
                          WidgetsBinding.instance
                              .addPostFrameCallback((_) => initMap());
                        } else {
                          initMap();
                        }
                      },
                      isFollowPaused: _isFollowPaused,
                      onFollowPausedChanged: (paused) {
                        if (mounted && _isFollowPaused != paused) {
                          setState(() => _isFollowPaused = paused);
                        }
                      },
                      onUserInteracting: (interacting) {
                        _userInteracting = interacting;
                      },
                      onTapMap: () {
                        if (_selectedId != null) {
                          setState(() => _selectedId = null);
                        }
                      },
                      onSelectVehicle: _selectVehicle,
                      route: dailyDataAsync.valueOrNull?.route ?? [],
                      stoppages: dailyDataAsync.valueOrNull?.stoppages ?? [],
                      showTrail: true,
                      showFullTrail: _showTodayHistoryRoute,
                      onTapStoppage: _showStoppageCard,
                    ),
            ),

            // Legibility scrim behind the top controls.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.paddingOf(context).top + 90,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(gradient: AppColors.mapTopScrim),
                ),
              ),
            ),

            if (following != null)
              NotificationListener<DraggableScrollableNotification>(
                onNotification: (notification) {
                  _sheetExtentNotifier.value = notification.extent;
                  if (notification.extent > 0.5 && !_isShowingOverallTrip) {
                    _isShowingOverallTrip = true;
                    _fitRoute(_followingId);
                  } else if (notification.extent <= 0.5 &&
                      _isShowingOverallTrip) {
                    _isShowingOverallTrip = false;
                    _focusVehicle(_followingId);
                  }
                  return false;
                },
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.touch,
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.trackpad,
                    },
                  ),
                  child: DraggableScrollableSheet(
                    key: ValueKey<String>(
                        'sheet_${following.id}_${_selectedId != null}'),
                    initialChildSize: _selectedId != null ? 0.10 : 0.32,
                    minChildSize: 0.08,
                    maxChildSize: 0.85,
                    builder: (ctx, scrollController) {
                      return VehiclePeekSheet(
                        vehicleId: following.id,
                        isFollowing: _followingId == following.id,
                        onToggleFollow: () {
                          _setFollowingId(_followingId == following.id
                              ? null
                              : following.id);
                        },
                        onOpenDetails: () {
                          context.push('/vehicle/${following.id}?tab=history');
                        },
                        scrollController: scrollController,
                      );
                    },
                  ),
                ),
              ),

            if (following != null && _isFollowPaused)
              ValueListenableBuilder<double>(
                valueListenable: _sheetExtentNotifier,
                builder: (context, extent, child) {
                  final double screenH = MediaQuery.sizeOf(context).height;
                  final double bottomOffset = (screenH * extent) + 16.0;
                  final ThemeData theme = Theme.of(context);
                  return Positioned(
                    bottom: bottomOffset,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: PointerInterceptor(
                        child: Material(
                          elevation: 6,
                          shadowColor: Colors.black45,
                          borderRadius: BorderRadius.circular(24),
                          color: theme.colorScheme.primary,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: _recenterFollow,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.my_location_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Re-center',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.2,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

            Positioned(
              top: MediaQuery.paddingOf(context).top + 10,
              right: Gap.lg,
              child: PointerInterceptor(
                child: Column(
                  children: <Widget>[
                    if (following != null) ...[
                      // WhatsApp Share Location Button (Green)
                      Material(
                        elevation: 4,
                        shape: const CircleBorder(),
                        color: const Color(0xFF25D366),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () =>
                              ShareHelper.shareVehicleLocation(following),
                          child: const SizedBox(
                            width: 44,
                            height: 44,
                            child: Icon(Icons.share_rounded,
                                color: Colors.white, size: 22),
                          ),
                        ),
                      ),
                      const SizedBox(height: Gap.sm),
                    ],
                    _MapButton(
                      icon: Icons.layers_rounded,
                      tooltip: 'Change map style',
                      backgroundColor: const Color(0xFF4F46E5),
                      onTap: _showMapStylePicker,
                    ),
                    const SizedBox(height: Gap.sm),
                    _MapButton(
                      icon: Icons.fit_screen_rounded,
                      tooltip: 'Fit all vehicles',
                      backgroundColor: const Color(0xFF0284C7),
                      onTap: () => _fitAll(visibleVehicles),
                    ),
                    const SizedBox(height: Gap.sm),
                    _MapButton(
                      icon: Icons.add_rounded,
                      tooltip: 'Zoom in',
                      backgroundColor: const Color(0xFF0F172A),
                      onTap: () {
                        if (_useGoogleMap) {
                          _googleMap.zoomIn();
                        } else {
                          _map.move(
                            _map.camera.center,
                            (_map.camera.zoom + 1).clamp(2, _style.maxZoom),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: Gap.sm),
                    _MapButton(
                      icon: Icons.remove_rounded,
                      tooltip: 'Zoom out',
                      backgroundColor: const Color(0xFF475569),
                      onTap: () {
                        if (_useGoogleMap) {
                          _googleMap.zoomOut();
                        } else {
                          _map.move(
                            _map.camera.center,
                            (_map.camera.zoom - 1).clamp(2, _style.maxZoom),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: Gap.sm),
                    // Toggle button: shows today's route & numbered stops; tap again to return to live map
                    _MapButton(
                      icon: _showTodayHistoryRoute
                          ? Icons.alt_route_rounded
                          : Icons.route_rounded,
                      tooltip: _showTodayHistoryRoute
                          ? 'Return to Live Map'
                          : "Show today's route & stops",
                      backgroundColor: const Color(0xFFEA580C),
                      activeColor: const Color(0xFF059669),
                      isActive: _showTodayHistoryRoute,
                      onTap: () {
                        setState(() {
                          _showTodayHistoryRoute = !_showTodayHistoryRoute;
                        });
                        if (_showTodayHistoryRoute) {
                          final String activeId =
                              _selectedId ?? _followingId ?? '';
                          if (activeId.isNotEmpty) {
                            _fitRoute(activeId);
                          }
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            // Header positioned on top of sheets and other controls
            Positioned(
              top: MediaQuery.paddingOf(context).top + Gap.sm,
              left: Gap.md,
              right: 68,
              child: PointerInterceptor(
                child: _MapHeader(
                  // Counts follow what the map shows (the selected group)
                  onlineCount: visibleVehicles
                      .where((Vehicle v) =>
                          v.status != VehicleStatus.offline &&
                          v.status != VehicleStatus.noData)
                      .length,
                  totalCount: visibleVehicles.length,
                  following: following,
                  currentTime: _now,
                  isHistoryMode: _isHistoryMode,
                  onStopFollowing: _handleBack,
                  onBack: _handleBack,
                  onToggleHistoryMode: _toggleHistoryMode,
                  onRecenter: following != null && following.hasLocation
                      ? _recenterFollow
                      : null,
                  onRefresh: () {
                    ref.invalidate(fleetProvider);
                    if (activeId.isNotEmpty) {
                      ref.invalidate(vehicleDailyHistoryProvider(activeId));
                    }
                  },
                ),
              ),
            ),

            if (!_useGoogleMap)
              Positioned(
                right: 0,
                bottom: 0,
                child: SafeArea(child: OsmAttribution(style: _style)),
              ),

            if (fleet.isLoading)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0xAA070B16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (located == 0 && vehicles.isNotEmpty)
              const Align(
                alignment: Alignment.center,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: Gap.lg),
                  child: _NoLocationCard(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MapHeader extends StatelessWidget {
  const _MapHeader({
    required this.onlineCount,
    required this.totalCount,
    this.following,
    required this.currentTime,
    required this.isHistoryMode,
    required this.onStopFollowing,
    required this.onToggleHistoryMode,
    this.onBack,
    this.onRecenter,
    this.onRefresh,
  });

  final int onlineCount;
  final int totalCount;
  final Vehicle? following;
  final DateTime currentTime;
  final bool isHistoryMode;
  final VoidCallback onStopFollowing;
  final VoidCallback? onBack;
  final ValueChanged<bool> onToggleHistoryMode;
  final VoidCallback? onRecenter;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    if (following != null) {
      final DateTime? packetTime =
          following!.lastPacketAt ?? following!.statusChangedAt;
      final String liveTimeStr = packetTime != null
          ? Fmt.time12Sec(packetTime)
          : Fmt.time12Sec(currentTime);
      final String relStr =
          packetTime != null ? Fmt.relative(packetTime) : 'live';

      final Color statusColor = switch (following!.status) {
        VehicleStatus.moving => const Color(0xFF22C55E),
        VehicleStatus.idle => const Color(0xFFF59E0B),
        VehicleStatus.stopped => const Color(0xFF94A3B8),
        VehicleStatus.offline => const Color(0xFFEF4444),
        VehicleStatus.noData => const Color(0xFF64748B),
      };

      final String statusText = switch (following!.status) {
        VehicleStatus.moving =>
          'Moving ${following!.speed.toStringAsFixed(0)} km/h',
        VehicleStatus.idle => 'Idle',
        VehicleStatus.stopped => 'Stopped',
        VehicleStatus.offline => 'No Data',
        VehicleStatus.noData => 'Offline',
      };

      return Align(
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            // White Circular Back button matching reference image
            Material(
              shape: const CircleBorder(),
              color: theme.colorScheme.surface,
              elevation: 4,
              shadowColor: Colors.black26,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () {
                  debugPrint(
                      '[LiveMapScreen] Back button tapped in _MapHeader!');
                  (onBack ?? onStopFollowing)();
                },
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Icon(
                      Icons.arrow_back_rounded,
                      size: 24,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Vehicle Name & Live Telemetry Time Badge
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    following!.displayName.replaceAll('_', ' ').toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      shadows: <Shadow>[
                        Shadow(
                            color: Colors.black,
                            blurRadius: 6,
                            offset: Offset(0, 1)),
                        Shadow(
                            color: Colors.black,
                            blurRadius: 12,
                            offset: Offset(0, 2)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  // Live Time Pill Badge
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.25),
                        width: 0.8,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black38,
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: statusColor.withValues(alpha: 0.8),
                                blurRadius: 4,
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'LIVE $liveTimeStr • $relStr ($statusText)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Fleet view — back button with LIVE FLEET clock badge
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Material(
            shape: const CircleBorder(),
            color: theme.colorScheme.surface,
            elevation: 4,
            shadowColor: Colors.black26,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                debugPrint('[LiveMapScreen] Fleet view back button tapped!');
                (onBack ?? onStopFollowing)();
              },
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 22,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.25),
                  width: 0.8,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black38,
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF22C55E),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x9922C55E),
                          blurRadius: 5,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'LIVE ${Fmt.time12(currentTime)} • $totalCount vehicles • $onlineCount online',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.backgroundColor,
    this.activeColor = const Color(0xFF059669),
    this.isActive = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color backgroundColor;
  final Color activeColor;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    // Plain white buttons; only a switched-on button is filled with colour
    final Color fill = isActive ? activeColor : Colors.white;

    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 2,
        shadowColor: Colors.black26,
        shape: CircleBorder(
          side: BorderSide(
            color: isActive ? activeColor : Colors.black54,
            width: 1,
          ),
        ),
        color: fill,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: isActive ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoLocationCard extends StatelessWidget {
  const _NoLocationCard();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Container(
      padding: Gap.card,
      decoration: BoxDecoration(
        color: scheme.surfaceContainer.withValues(alpha: 0.96),
        borderRadius: Corners.rLg,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: const EmptyState(
        icon: Icons.location_off_rounded,
        title: 'No positions yet',
        message: 'None of your vehicles have reported a GPS fix recently. '
            'They will appear here as soon as they do.',
        compact: true,
      ),
    );
  }
}
