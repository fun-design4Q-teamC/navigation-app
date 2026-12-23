import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/mock_data.dart';
import '../../core/models/place_suggestion.dart';
import '../../core/models/route_place.dart';
import '../../core/services/places_service.dart';
import '../../core/theme/app_colors.dart';
import '../home/home_providers.dart';

/// 場所検索と同じ入力画面で、経由地を選ぶ。
class WaypointSearchOverlay extends ConsumerStatefulWidget {
  const WaypointSearchOverlay({
    super.key,
    required this.excludedIds,
    required this.onSelect,
    required this.onClose,
  });

  final Set<String> excludedIds;
  final ValueChanged<RoutePlace> onSelect;
  final VoidCallback onClose;

  @override
  ConsumerState<WaypointSearchOverlay> createState() =>
      _WaypointSearchOverlayState();
}

class _WaypointSearchOverlayState extends ConsumerState<WaypointSearchOverlay> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _autocompleteToken = 0;
  String _query = '';
  List<PlaceSuggestion> _suggestions = const [];
  bool _loading = false;
  bool _resolving = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    setState(() {
      _query = query;
      _error = null;
      _loading = trimmed.isNotEmpty;
      if (trimmed.isEmpty) {
        _suggestions = const [];
        _loading = false;
      }
    });
    if (trimmed.isEmpty) {
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _autocomplete(trimmed);
    });
  }

  Future<void> _autocomplete(String query) async {
    final token = ++_autocompleteToken;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final suggestions =
          await ref.read(placesServiceProvider).autocomplete(query);
      if (!mounted || token != _autocompleteToken) {
        return;
      }
      setState(() {
        _suggestions = suggestions;
        _loading = false;
      });
    } on PlacesException catch (error) {
      if (!mounted || token != _autocompleteToken) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
        _suggestions = const [];
      });
    } catch (_) {
      if (!mounted || token != _autocompleteToken) {
        return;
      }
      setState(() {
        _loading = false;
        _error = '場所の検索に失敗しました。しばらくしてから再度お試しください。';
        _suggestions = const [];
      });
    }
  }

  Future<void> _select(String placeId) async {
    if (_resolving) {
      return;
    }
    setState(() {
      _resolving = true;
      _error = null;
    });
    try {
      final spot =
          await ref.read(placesServiceProvider).getPlaceDetails(placeId);
      if (!mounted) {
        return;
      }
      if (widget.excludedIds.contains(spot.id)) {
        setState(() {
          _resolving = false;
          _error = 'すでにルートに含まれている場所です';
        });
        return;
      }
      widget.onSelect(MockData.placeFromSpot(spot));
    } on PlacesException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _resolving = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _resolving = false;
        _error = '場所の情報を取得できませんでした。しばらくしてから再度お試しください。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final showingPrompt = _query.trim().isEmpty;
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
                      onChanged: _onQueryChanged,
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
                    onPressed: widget.onClose,
                    child: const Text('閉じる'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _buildResults(showingPrompt)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResults(bool showingPrompt) {
    if (_resolving) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            if (_query.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _autocomplete(_query.trim()),
                child: const Text('再試行'),
              ),
            ],
          ],
        ),
      );
    }
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (showingPrompt) {
      return Align(
        alignment: Alignment.topLeft,
        child: Text(
          '経由地にする場所を検索してください',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    if (_suggestions.isEmpty) {
      return Center(
        child: Text(
          '候補が見つかりませんでした',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return ListView.separated(
      itemCount: _suggestions.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final suggestion = _suggestions[index];
        return ListTile(
          minVerticalPadding: 12,
          title: Text(suggestion.name),
          subtitle: suggestion.secondaryText.isEmpty
              ? null
              : Text(suggestion.secondaryText),
          onTap: () => _select(suggestion.placeId),
        );
      },
    );
  }
}
