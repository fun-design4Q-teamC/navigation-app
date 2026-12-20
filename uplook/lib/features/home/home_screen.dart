import 'dart:async';

import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/favorite_photo.dart';
import '../../core/models/spot.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/models/mock_data.dart';
import '../../core/widgets/square_photo_card.dart';
import '../goal/trip_photo_dialog.dart';
import '../history/trip_favorite_provider.dart';
import '../route_setup/route_plan_provider.dart';
import 'home_providers.dart';
import 'map_marker_factory.dart';

const _hakodateTarget = LatLng(41.7667, 140.7168);

bool get _inWidgetTest =>
    WidgetsBinding.instance.runtimeType.toString().contains(
      'TestWidgetsFlutterBinding',
    );

/// タブ「地図」。函館のスポット探しとお気に入り写真を扱う。
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};
  double _heading = 0;
  bool _myLocationEnabled = false;
  StreamSubscription<CompassEvent>? _compassSub;

  @override
  void initState() {
    super.initState();
    if (!_inWidgetTest) {
      _compassSub = FlutterCompass.events?.listen((event) {
        final heading = event.heading;
        if (heading == null || !mounted) {
          return;
        }
        setState(() => _heading = heading);
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildMarkers());
  }

  @override
  void dispose() {
    _compassSub?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _rebuildMarkers() async {
    if (_inWidgetTest) {
      return;
    }
    final home = ref.read(homeControllerProvider);
    final photos = _favoritePhotos(home, watch: false);
    final markers = <Marker>{};
    for (final spot in MockData.spots) {
      markers.add(
        Marker(
          markerId: MarkerId('spot-${spot.id}'),
          position: LatLng(spot.latitude, spot.longitude),
          icon: await MapMarkerFactory.spotChip(
            spot.name,
            selected: home.selectedSpot?.id == spot.id,
          ),
          anchor: const Offset(0.5, 1),
          onTap: () => ref.read(homeControllerProvider.notifier).selectSpot(spot),
        ),
      );
    }
    for (final photo in photos) {
      markers.add(
        Marker(
          markerId: MarkerId('photo-${photo.id}'),
          position: LatLng(photo.latitude, photo.longitude),
          icon: await MapMarkerFactory.photoPin(
            highlighted: home.highlightedPhotoId == photo.id,
            photoBytes: photo.photoBytes,
          ),
          anchor: const Offset(0.5, 1),
          onTap: () => ref.read(homeControllerProvider.notifier).openPhoto(photo),
        ),
      );
    }
    if (!mounted) {
      return;
    }
    setState(() => _markers = markers);
  }

  Future<void> _moveTo(LatLng target) async {
    await _mapController?.animateCamera(
      CameraUpdate.newLatLngZoom(target, 16),
    );
  }

  Future<void> _goToCurrentLocation() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      _showMessage('位置情報サービスがオフです');
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _showMessage('現在地の利用が許可されていません');
      return;
    }
    if (mounted) {
      setState(() => _myLocationEnabled = true);
    }
    final position = await Geolocator.getCurrentPosition();
    await _moveTo(LatLng(position.latitude, position.longitude));
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showPhotoOnMap(FavoritePhoto photo) async {
    ref.read(homeControllerProvider.notifier).highlightPhoto(photo.id);
    await _moveTo(LatLng(photo.latitude, photo.longitude));
    await _rebuildMarkers();
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(homeControllerProvider);
    final favoritePhotos = _favoritePhotos(home);
    ref.listen(tripFavoritePhotosProvider, (previous, next) {
      _rebuildMarkers();
    });
    ref.listen(homeControllerProvider, (previous, next) {
      if (previous?.results != next.results ||
          previous?.selectedSpot?.id != next.selectedSpot?.id ||
          previous?.highlightedPhotoId != next.highlightedPhotoId ||
          previous?.favoritePhotoIds != next.favoritePhotoIds) {
        _rebuildMarkers();
      }
      final photo = next.selectedPhoto;
      if (photo != null && previous?.selectedPhoto?.id != photo.id) {
        _openPhotoDetail(photo);
      }
    });

    return Stack(
      children: [
        Positioned.fill(child: _buildMap(home)),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: _SearchBarButton(
              onTap: () => ref.read(homeControllerProvider.notifier).openSearch(),
            ),
          ),
        ),
        Positioned(
          right: 16,
          bottom: home.selectedSpot == null ? 148 : 280,
          child: Column(
            children: [
              _RoundMapButton(
                tooltip: '現在地',
                onTap: _goToCurrentLocation,
                child: const Icon(
                  Icons.my_location,
                  color: AppColors.onBrown,
                  size: 20,
                ),
              ),
              const SizedBox(height: 10),
              _CompassBadge(heading: _heading),
            ],
          ),
        ),
        if (home.selectedSpot != null)
          _SpotSheet(
            spot: home.selectedSpot!,
            onClose: () => ref.read(homeControllerProvider.notifier).clearSpot(),
            onGo: () {
              ref
                  .read(routePlanProvider.notifier)
                  .setDestination(MockData.placeFromSpot(home.selectedSpot!));
              context.push(AppRoutes.routeSetup);
            },
            onCall: () => _confirmCall(home.selectedSpot!),
          )
        else
          _FavoritesSheet(
            photos: favoritePhotos,
            expanded: home.favoritesExpanded,
            onExpanded: (expanded) {
              ref
                  .read(homeControllerProvider.notifier)
                  .setFavoritesExpanded(expanded);
            },
            onPhotoTap: (photo) {
              ref.read(homeControllerProvider.notifier).openPhoto(photo);
            },
          ),
        if (home.searchOpen) const _SearchOverlay(),
      ],
    );
  }

  Widget _buildMap(HomeState home) {
    if (_inWidgetTest) {
      return _TestMap(
        spots: MockData.spots,
        photos: _favoritePhotos(home),
        highlightedPhotoId: home.highlightedPhotoId,
        onSpotTap: (spot) {
          ref.read(homeControllerProvider.notifier).selectSpot(spot);
        },
        onPhotoTap: (photo) {
          ref.read(homeControllerProvider.notifier).openPhoto(photo);
        },
      );
    }

    return GoogleMap(
      initialCameraPosition: const CameraPosition(
        target: _hakodateTarget,
        zoom: 15.2,
      ),
      markers: _markers,
      myLocationEnabled: _myLocationEnabled,
      myLocationButtonEnabled: false,
      compassEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      onMapCreated: (controller) => _mapController = controller,
      onTap: (_) => ref.read(homeControllerProvider.notifier).clearSpot(),
    );
  }

  List<FavoritePhoto> _favoritePhotos(HomeState home, {bool watch = true}) {
    final tripPhotos = watch
        ? ref.watch(tripFavoritePhotosProvider).value ?? const <FavoritePhoto>[]
        : ref.read(tripFavoritePhotosProvider).value ?? const <FavoritePhoto>[];
    return [...home.favoritePhotos, ...tripPhotos];
  }

  Future<void> _openPhotoDetail(FavoritePhoto photo) async {
    if (photo.fromTrip) {
      await showFavoriteTripDialog(context: context, photo: photo);
      if (mounted) {
        ref.read(homeControllerProvider.notifier).closePhoto();
      }
      return;
    }
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '閉じる',
      barrierColor: AppColors.textPrimary.withValues(alpha: 0.28),
      pageBuilder: (context, animation, secondaryAnimation) {
        return _PhotoDetailDialog(
          photo: photo,
          isFavorite: ref
              .read(homeControllerProvider)
              .favoritePhotoIds
              .contains(photo.id),
          onToggleFavorite: () {
            ref.read(homeControllerProvider.notifier).toggleFavorite(photo.id);
          },
          onShowOnMap: () {
            Navigator.of(context).pop();
            _showPhotoOnMap(photo);
          },
          onGo: () {
            Navigator.of(context).pop();
            ref
                .read(routePlanProvider.notifier)
                .setDestination(MockData.placeFromPhoto(photo));
            context.push(AppRoutes.routeSetup);
          },
        );
      },
    );
    if (mounted) {
      ref.read(homeControllerProvider.notifier).closePhoto();
    }
  }

  Future<void> _confirmCall(Spot spot) async {
    final shouldCall = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: AppColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: AppColors.border),
          ),
          title: const Text('お店への電話'),
          content: Text('${spot.name}\n${spot.phoneNumber} に発信しますか？'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('キャンセル'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('発信する'),
            ),
          ],
        );
      },
    );
    if (shouldCall == true && mounted) {
      _showMessage('確認しました。発信は端末の電話アプリで行います。');
    }
  }
}

class _SearchBarButton extends StatelessWidget {
  const _SearchBarButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: AppColors.shadow,
                blurRadius: 4,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: const Row(
            children: [
              Icon(Icons.search, color: AppColors.textPrimary),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '場所を検索',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                  ),
                ),
              ),
              Icon(Icons.mic_none, color: AppColors.textPrimary),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundMapButton extends StatelessWidget {
  const _RoundMapButton({
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.brownButton,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Center(child: child)),
        ),
      ),
    );
  }
}

class _CompassBadge extends StatelessWidget {
  const _CompassBadge({required this.heading});

  final double heading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '方位',
      child: Transform.rotate(
        angle: -heading * 3.1415926535 / 180,
        child: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.brownButton,
            shape: BoxShape.circle,
          ),
          child: const Text(
            'N',
            style: TextStyle(
              color: AppColors.onBrown,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoritesSheet extends StatefulWidget {
  const _FavoritesSheet({
    required this.photos,
    required this.expanded,
    required this.onExpanded,
    required this.onPhotoTap,
  });

  final List<FavoritePhoto> photos;
  final bool expanded;
  final ValueChanged<bool> onExpanded;
  final ValueChanged<FavoritePhoto> onPhotoTap;

  @override
  State<_FavoritesSheet> createState() => _FavoritesSheetState();
}

class _FavoritesSheetState extends State<_FavoritesSheet> {
  final _sheetController = DraggableScrollableController();

  @override
  void didUpdateWidget(covariant _FavoritesSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expanded != widget.expanded && _sheetController.isAttached) {
      _sheetController.animateTo(
        widget.expanded ? 0.52 : 0.16,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: widget.expanded ? 0.52 : 0.16,
      minChildSize: 0.14,
      maxChildSize: 0.62,
      builder: (context, controller) {
        return DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(23)),
            border: Border(
              top: BorderSide(color: AppColors.border),
              left: BorderSide(color: AppColors.border),
              right: BorderSide(color: AppColors.border),
            ),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => widget.onExpanded(!widget.expanded),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.favorite_border,
                        color: AppColors.textPrimary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'お気に入り写真',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        '${widget.photos.length}件',
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: widget.photos.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemBuilder: (context, index) {
                  final photo = widget.photos[index];
                  return GestureDetector(
                    onTap: () => widget.onPhotoTap(photo),
                    child: SquarePhotoCard(
                      caption: photo.title,
                      subtitle: photo.fromTrip
                          ? formatVisitDate(photo.capturedAt)
                          : _formatDistance(photo.distanceMeters),
                      image: photo.photoBytes == null
                          ? null
                          : MemoryImage(photo.photoBytes!),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SpotSheet extends StatelessWidget {
  const _SpotSheet({
    required this.spot,
    required this.onClose,
    required this.onGo,
    required this.onCall,
  });

  final Spot spot;
  final VoidCallback onClose;
  final VoidCallback onGo;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Align(
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(23)),
          border: Border(
            top: BorderSide(color: AppColors.border),
            left: BorderSide(color: AppColors.border),
            right: BorderSide(color: AppColors.border),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(spot.name, style: textTheme.headlineMedium),
                  ),
                  IconButton(
                    onPressed: onClose,
                    tooltip: '閉じる',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.brownButton,
                      foregroundColor: AppColors.onBrown,
                      minimumSize: const Size(44, 44),
                    ),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(spot.address, style: textTheme.bodySmall),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: onGo,
                        icon: const Icon(Icons.directions_walk, size: 18),
                        label: const Text('ここへ行く'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: onCall,
                      icon: const Icon(Icons.phone, size: 18),
                      label: const Text('電話'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Text('営業時間', style: textTheme.labelMedium),
              const SizedBox(height: 8),
              Text(
                '${spot.isOpen ? '営業中' : '営業時間外'}  ${spot.openingHours}',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 6),
              Text(spot.category, style: textTheme.bodySmall),
              const SizedBox(height: 12),
              Text(spot.phoneNumber, style: textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoDetailDialog extends StatelessWidget {
  const _PhotoDetailDialog({
    required this.photo,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onShowOnMap,
    required this.onGo,
  });

  final FavoritePhoto photo;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onShowOnMap;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Material(
          color: AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(21),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.photoPlaceholder,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.landscape_outlined,
                      size: 48,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text(photo.title, style: textTheme.titleMedium),
                    ),
                    IconButton(
                      onPressed: onToggleFavorite,
                      tooltip: 'お気に入り',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.brownButton,
                        foregroundColor: AppColors.onBrown,
                        minimumSize: const Size(44, 44),
                      ),
                      icon: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                      ),
                    ),
                  ],
                ),
                Text(_formatDateTime(photo.capturedAt), style: textTheme.bodySmall),
                Text(photo.address, style: textTheme.bodySmall),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: onShowOnMap,
                    child: const Text('撮影地点を地図で表示'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: onGo,
                    child: const Text('ここへ行く'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SearchOverlay extends ConsumerStatefulWidget {
  const _SearchOverlay();

  @override
  ConsumerState<_SearchOverlay> createState() => _SearchOverlayState();
}

class _SearchOverlayState extends ConsumerState<_SearchOverlay> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: ref.read(homeControllerProvider).query,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(homeControllerProvider);
    return Material(
      color: AppColors.background.withValues(alpha: 0.96),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      onChanged: (value) {
                        ref.read(homeControllerProvider.notifier).search(value);
                      },
                      decoration: InputDecoration(
                        hintText: '場所を検索',
                        filled: true,
                        fillColor: AppColors.surfaceMuted,
                        prefixIcon: const Icon(Icons.search),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(13),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () {
                      ref.read(homeControllerProvider.notifier).closeSearch();
                    },
                    child: const Text('閉じる'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: home.results.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final spot = home.results[index];
                    return ListTile(
                      minVerticalPadding: 12,
                      title: Text(spot.name),
                      subtitle: Text('${spot.area} ・ ${spot.address}'),
                      onTap: () {
                        ref.read(homeControllerProvider.notifier).selectSpot(spot);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TestMap extends StatelessWidget {
  const _TestMap({
    required this.spots,
    required this.photos,
    required this.highlightedPhotoId,
    required this.onSpotTap,
    required this.onPhotoTap,
  });

  final List<Spot> spots;
  final List<FavoritePhoto> photos;
  final String? highlightedPhotoId;
  final ValueChanged<Spot> onSpotTap;
  final ValueChanged<FavoritePhoto> onPhotoTap;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.mapSurface,
      child: Stack(
        children: [
          const Center(child: Text('函館の地図')),
          for (final spot in spots.take(3))
            Positioned(
              left: 24.0 + spots.indexOf(spot) * 20,
              top: 120.0 + spots.indexOf(spot) * 48,
              child: TextButton(
                onPressed: () => onSpotTap(spot),
                child: Text(spot.name),
              ),
            ),
          for (final photo in photos)
            Positioned(
              right: 24,
              top: 180.0 + photos.indexOf(photo) * 48,
              child: TextButton(
                onPressed: () => onPhotoTap(photo),
                child: Text(
                  highlightedPhotoId == photo.id
                      ? '${photo.title}（選択中）'
                      : photo.title,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _formatDistance(int meters) {
  if (meters >= 1000) {
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }
  return '$meters m';
}

String _formatDateTime(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${date.year}.$month.$day  $hour:$minute';
}
