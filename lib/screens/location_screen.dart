import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/location_provider.dart';
import '../theme.dart';
import '../widgets/location_feedback.dart';
import '../widgets/ui/app_button.dart';

/// Full-page city picker (p11). The chosen city only prioritises the feed —
/// it never hides events — so this screen is a preference, not a filter.
class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  late String? _selected;
  late bool _useGps;
  bool _applying = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    final state = ref.read(locationControllerProvider);
    _selected = state.city;
    _useGps = false;
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    if (_applying) return;
    if (_useGps) {
      setState(() => _applying = true);
      await ref.read(locationControllerProvider.notifier).useMyLocation();
      if (!mounted) return;
      setState(() => _applying = false);
      showLocationOutcome(
        context,
        ref,
        ref.read(locationControllerProvider).status,
      );
    } else {
      ref.read(locationControllerProvider.notifier).select(_selected);
    }
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(locationOptionsProvider).valueOrNull ?? const [];
    final query = _search.text.trim().toLowerCase();
    final cities = query.isEmpty
        ? options
        : options.where((c) => c.toLowerCase().contains(query)).toList();

    return Scaffold(
      backgroundColor: CluvoTheme.paper,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _TopBar(
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/home');
                }
              },
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    children: [
                      _SearchField(
                        controller: _search,
                        onClear: () => _search.clear(),
                      ),
                      const SizedBox(height: 16),
                      _CurrentLocationCard(
                        selected: _useGps,
                        onTap: () => setState(() {
                          _useGps = !_useGps;
                          if (_useGps) _selected = null;
                        }),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Popular cities',
                        style: CluvoTheme.body(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: CluvoTheme.muted,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _CityRow(
                        title: 'Anywhere',
                        subtitle: 'Don’t prioritise a city',
                        selected: !_useGps && _selected == null,
                        onTap: () => setState(() {
                          _useGps = false;
                          _selected = null;
                        }),
                      ),
                      for (final city in cities)
                        _CityRow(
                          title: city,
                          selected: !_useGps && _selected == city,
                          onTap: () => setState(() {
                            _useGps = false;
                            _selected = city;
                          }),
                        ),
                      if (cities.isEmpty && query.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Text(
                            'No cities match “${_search.text.trim()}”.',
                            textAlign: TextAlign.center,
                            style: CluvoTheme.body(
                              fontSize: 13,
                              color: CluvoTheme.muted,
                              height: 1.5,
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      Text(
                        'Your pick only changes what we show first — nothing '
                        'is hidden.',
                        style: CluvoTheme.body(
                          fontSize: 12.5,
                          color: CluvoTheme.muted,
                          height: 1.55,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            DecoratedBox(
              decoration: const BoxDecoration(
                color: CluvoTheme.paper,
                border: Border(top: BorderSide(color: CluvoTheme.line)),
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                      child: AppButton(
                        label: 'Apply location',
                        loading: _applying,
                        onPressed: _apply,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: CluvoTheme.appBarHeight,
      child: Row(
        children: [
          const SizedBox(width: 12),
          Material(
            color: CluvoTheme.white,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onBack,
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 16,
                  color: CluvoTheme.ink,
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                'Choose location',
                style: CluvoTheme.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: CluvoTheme.ink,
                  height: 1.2,
                ),
              ),
            ),
          ),
          const SizedBox(width: 52),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onClear});

  final TextEditingController controller;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: CluvoTheme.white,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              style: CluvoTheme.body(fontSize: 14, color: CluvoTheme.ink),
              decoration: InputDecoration(
                hintText: 'Search city or area',
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintStyle: CluvoTheme.body(
                  fontSize: 14,
                  color: CluvoTheme.muted,
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: onClear,
              child: const Icon(
                Icons.close_rounded,
                size: 18,
                color: CluvoTheme.muted,
              ),
            )
          else
            Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: CluvoTheme.accent,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_rounded,
                size: 15,
                color: CluvoTheme.white,
              ),
            ),
        ],
      ),
    );
  }
}

class _CurrentLocationCard extends StatelessWidget {
  const _CurrentLocationCard({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CluvoTheme.accentTint,
      borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: selected ? CluvoTheme.accent : CluvoTheme.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: CluvoTheme.accent,
                    width: selected ? 0 : 1.5,
                  ),
                ),
                child: Icon(
                  Icons.my_location_rounded,
                  size: 17,
                  color: selected ? CluvoTheme.white : CluvoTheme.accent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Use current location',
                      style: CluvoTheme.body(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: CluvoTheme.ink,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Allow access to find events near you',
                      style: CluvoTheme.body(
                        fontSize: 12.5,
                        color: CluvoTheme.muted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: CluvoTheme.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: CluvoTheme.body(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                        color: CluvoTheme.ink,
                        height: 1.3,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: CluvoTheme.body(
                          fontSize: 12.5,
                          color: CluvoTheme.muted,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: selected ? CluvoTheme.accent : CluvoTheme.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? CluvoTheme.accent : CluvoTheme.line,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? Center(
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: CluvoTheme.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
