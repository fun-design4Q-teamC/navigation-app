import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/favorite_photo.dart';
import '../../core/models/search_history_entry.dart';
import '../../core/models/spot.dart';
import '../../core/router/app_router.dart';
import '../../core/services/haptics_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/permission_dialog.dart';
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
  double _mapBearing = 0;
  CameraPosition _cameraPosition = const CameraPosition(
    target: _hakodateTarget,
    zoom: 15.2,
  );
  bool _myLocationEnabled = false;
  bool _ignoreNextMapTap = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _rebuildMarkers());
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _resetMapNorth() async {
    final controller = _mapController;
    if (controller == null) {
      return;
    }
    await controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: _cameraPosition.target,
          zoom: _cameraPosition.zoom,
          tilt: _cameraPosition.tilt,
          bearing: 0,
        ),
      ),
    );
    if (mounted) {
      setState(() => _mapBearing = 0);
    }
  }

  Future<void> _rebuildMarkers() async {
    if (_inWidgetTest) {
      return;
    }
    final home = ref.read(homeControllerProvider);
    final photos = _favoritePhotos(home, watch: false);
    final markers = <Marker>{};
    for (final photo in photos) {
      markers.add(
        Marker(
          markerId: MarkerId('photo-${photo.id}'),
          position: LatLng(photo.latitude, photo.longitude),
          icon: await MapMarkerFactory.photoPin(
            highlighted: home.highlightedPhotoId == photo.id,
            photoBytes: photo.photoBytes,
          ),
          anchor: MapMarkerFactory.photoPinAnchor,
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
      if (mounted) {
        await showPermissionSettingsDialog(
          context: context,
          title: '現在地を使えません',
          message: '徒歩案内には位置情報の許可が必要です。設定アプリで位置情報を許可してください。',
        );
      }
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
      if (previous?.highlightedPhotoId != next.highlightedPhotoId ||
          previous?.favoritePhotoIds != next.favoritePhotoIds) {
        _rebuildMarkers();
      }
      final spot = next.selectedSpot;
      if (spot != null && previous?.selectedSpot?.id != spot.id) {
        _moveTo(LatLng(spot.latitude, spot.longitude));
      }
      final photo = next.selectedPhoto;
      if (photo != null && previous?.selectedPhoto?.id != photo.id) {
        _openPhotoDetail(photo);
      }
      final error = next.searchError;
      if (error != null &&
          error != previous?.searchError &&
          !next.searchOpen) {
        _showMessage(error);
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
              _CompassBadge(
                bearing: _mapBearing,
                onTap: _resetMapNorth,
              ),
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
        if (home.spotLoading)
          const ColoredBox(
            color: Color(0x33000000),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Widget _buildMap(HomeState home) {
    if (_inWidgetTest) {
      return _TestMap(
        photos: _favoritePhotos(home),
        highlightedPhotoId: home.highlightedPhotoId,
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
      rotateGesturesEnabled: true,
      onCameraMove: (position) {
        _cameraPosition = position;
        if ((position.bearing - _mapBearing).abs() < 0.2) {
          return;
        }
        setState(() => _mapBearing = position.bearing);
      },
      onCameraIdle: () {
        if ((_cameraPosition.bearing - _mapBearing).abs() < 0.05) {
          return;
        }
        setState(() => _mapBearing = _cameraPosition.bearing);
      },
      onTap: (_) {
        if (_ignoreNextMapTap) {
          _ignoreNextMapTap = false;
          return;
        }
        ref.read(homeControllerProvider.notifier).clearSpot();
      },
      onPointOfInterestTap: (poi) {
        _ignoreNextMapTap = true;
        ref
            .read(homeControllerProvider.notifier)
            .openPlace(poi.value, saveHistory: false);
      },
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
          onToggleFavorite: () {
            ref.read(hapticsProvider).selection();
            final wasFavorite = ref
                .read(homeControllerProvider)
                .favoritePhotoIds
                .contains(photo.id);
            ref.read(homeControllerProvider.notifier).toggleFavorite(photo.id);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    wasFavorite ? 'お気に入りを解除しました' : 'お気に入りに登録しました',
                  ),
                ),
              );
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.white,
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
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: const SizedBox(
            height: 48,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Row(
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
                ],
              ),
            ),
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
  const _CompassBadge({
    required this.bearing,
    required this.onTap,
  });

  final double bearing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '北を上にする',
      child: Material(
        color: AppColors.brownButton,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Transform.rotate(
              angle: -bearing * 3.1415926535 / 180,
              child: const Center(
                child: Text(
                  'N',
                  style: TextStyle(
                    color: AppColors.onBrown,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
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
              const SizedBox(height: 2),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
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
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.58,
        ),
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
        child: SingleChildScrollView(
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
              if (spot.photoUrl != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    spot.photoUrl!,
                    height: 120,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox.shrink();
                    },
                  ),
                ),
              ],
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
                  if (spot.phoneNumber.isNotEmpty) ...[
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
              if (spot.phoneNumber.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(spot.phoneNumber, style: textTheme.bodyMedium),
              ],
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _PhotoDetailDialog extends ConsumerWidget {
  const _PhotoDetailDialog({
    required this.photo,
    required this.onToggleFavorite,
    required this.onShowOnMap,
    required this.onGo,
  });

  final FavoritePhoto photo;
  final VoidCallback onToggleFavorite;
  final VoidCallback onShowOnMap;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final isFavorite = ref
        .watch(homeControllerProvider)
        .favoritePhotoIds
        .contains(photo.id);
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
                      tooltip: isFavorite ? 'お気に入りを解除' : 'お気に入りに登録',
                      style: IconButton.styleFrom(
                        backgroundColor: isFavorite
                            ? AppColors.brownButton
                            : AppColors.surfaceMuted,
                        foregroundColor: isFavorite
                            ? AppColors.onBrown
                            : AppColors.brownButton,
                        side: const BorderSide(color: AppColors.brownButton),
                        minimumSize: const Size(44, 44),
                      ),
                      icon: Icon(
                        isFavorite ? Icons.favorite : Icons.favorite_border,
                      ),
                    ),
                  ],
                ),
                Text(
                  isFavorite ? 'お気に入りに登録済み' : 'お気に入りから外れています',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isFavorite
                        ? AppColors.brownButton
                        : AppColors.textSecondary,
                  ),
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

  Future<void> _openPlace(String placeId) async {
    await ref.read(homeControllerProvider.notifier).openPlace(placeId);
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(homeControllerProvider);
    final showingHistory = home.query.trim().isEmpty;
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
                        ref
                            .read(homeControllerProvider.notifier)
                            .onQueryChanged(value);
                      },
                      decoration: InputDecoration(
                        hintText: '場所を検索',
                        filled: true,
                        fillColor: AppColors.white,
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
              Expanded(child: _buildResults(home, showingHistory)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults(HomeState home, bool showingHistory) {
    if (home.searchError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              home.searchError!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                ref.read(homeControllerProvider.notifier).retrySearch();
              },
              child: const Text('再試行'),
            ),
          ],
        ),
      );
    }
    if (home.searchLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (showingHistory) {
      return _HistoryList(
        history: home.searchHistory,
        onTap: (entry) => _openPlace(entry.placeId),
        onRemove: (entry) {
          ref.read(homeControllerProvider.notifier).removeHistory(entry.placeId);
        },
        onClear: () {
          ref.read(homeControllerProvider.notifier).clearHistory();
        },
      );
    }
    if (home.suggestions.isEmpty) {
      return Center(
        child: Text(
          '候補が見つかりませんでした',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return ListView.separated(
      itemCount: home.suggestions.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final suggestion = home.suggestions[index];
        return ListTile(
          minVerticalPadding: 12,
          title: Text(suggestion.name),
          subtitle: suggestion.secondaryText.isEmpty
              ? null
              : Text(suggestion.secondaryText),
          onTap: () => _openPlace(suggestion.placeId),
        );
      },
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({
    required this.history,
    required this.onTap,
    required this.onRemove,
    required this.onClear,
  });

  final List<SearchHistoryEntry> history;
  final ValueChanged<SearchHistoryEntry> onTap;
  final ValueChanged<SearchHistoryEntry> onRemove;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (history.isEmpty) {
      return Align(
        alignment: Alignment.topLeft,
        child: Text('最近の検索履歴はありません', style: textTheme.bodyMedium),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('最近の検索履歴', style: textTheme.titleMedium),
            ),
            TextButton(
              onPressed: onClear,
              child: const Text('履歴を消去'),
            ),
          ],
        ),
        Expanded(
          child: ListView.separated(
            itemCount: history.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final entry = history[index];
              return ListTile(
                minVerticalPadding: 12,
                title: Text(entry.name),
                subtitle: entry.address.isEmpty ? null : Text(entry.address),
                onTap: () => onTap(entry),
                trailing: IconButton(
                  tooltip: '履歴から削除',
                  onPressed: () => onRemove(entry),
                  icon: const Icon(Icons.close),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _TestMap extends StatelessWidget {
  const _TestMap({
    required this.photos,
    required this.highlightedPhotoId,
    required this.onPhotoTap,
  });

  final List<FavoritePhoto> photos;
  final String? highlightedPhotoId;
  final ValueChanged<FavoritePhoto> onPhotoTap;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.mapSurface,
      child: Stack(
        children: [
          const Center(child: Text('函館の地図')),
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
