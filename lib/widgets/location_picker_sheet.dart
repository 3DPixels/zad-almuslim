import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';

import '../data/models/preset_location.dart';
import '../data/models/user_location.dart';
import '../data/repos/preset_locations_repo.dart';
import '../pages/home/cubits/prayer_times_cubit.dart';
import '../utils/app_colors.dart';

/// Dark-themed searchable bottom sheet allowing users to either switch back
/// to automatic GPS or pick any country & city worldwide manually.
class LocationPickerSheet extends StatefulWidget {
  const LocationPickerSheet({super.key});

  /// Opens the worldwide location picker modal bottom sheet.
  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const LocationPickerSheet(),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _isSelectedCity(
    UserLocation? current,
    PresetCountry country,
    PresetCity city,
  ) {
    if (current == null || current.source != LocationSource.manual) {
      return false;
    }
    return current.city == city.nameAr &&
        (current.countryCode == country.code ||
            current.country == country.nameAr);
  }

  Future<void> _onUseGpsPressed(BuildContext context) async {
    final cubit = context.read<PrayerTimesCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final wasManual = cubit.state.location?.source == LocationSource.manual;

    Navigator.pop(context);

    final outcome = await cubit.useGpsLocation();
    if (wasManual &&
        outcome != LocationStatus.success &&
        outcome != LocationStatus.loading) {
      final String message = switch (outcome) {
        LocationStatus.serviceDisabled =>
          'خدمة الموقع معطلة، تم الإبقاء على موقعك المحدد يدوياً',
        LocationStatus.permissionDenied ||
        LocationStatus.permissionPermanentlyDenied =>
          'صلاحية الموقع غير متاحة، تم الإبقاء على موقعك المحدد يدوياً',
        _ => 'تعذر تحديد الموقع عبر GPS، تم الإبقاء على موقعك المحدد يدوياً',
      };

      SnackBarAction? action;
      if (outcome == LocationStatus.serviceDisabled) {
        action = SnackBarAction(
          label: 'الإعدادات',
          textColor: AppColors.primary,
          onPressed: Geolocator.openLocationSettings,
        );
      } else if (outcome == LocationStatus.permissionPermanentlyDenied) {
        action = SnackBarAction(
          label: 'الإعدادات',
          textColor: AppColors.primary,
          onPressed: Geolocator.openAppSettings,
        );
      }

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message, style: const TextStyle(color: Colors.white)),
            backgroundColor: AppColors.darkGreenNavBarBG,
            behavior: SnackBarBehavior.floating,
            action: action,
          ),
        );
    }
  }

  Future<void> _onSelectCity(
    BuildContext context,
    PresetCountry country,
    PresetCity city,
  ) async {
    await context.read<PrayerTimesCubit>().selectManualLocation(
      country: country,
      city: city,
    );
    if (context.mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentLocation = context.select(
      (PrayerTimesCubit cubit) => cubit.state.location,
    );
    final isGpsActive =
        currentLocation != null &&
        currentLocation.source != LocationSource.manual;
    final searchResults = PresetLocationsRepo.search(_query);

    return DraggableScrollableSheet(
      initialChildSize: 0.82,
      minChildSize: 0.55,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        return Container(
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: const BoxDecoration(
            color: AppColors.darkPageBG,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.darkBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(
                              'اختيار الموقع',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const Text(
                              'اختر مدينتك يدوياً أو استخدم الموقع التلقائي (GPS)',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.hint,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close, color: AppColors.hint),
                        ),
                      ],
                    ),

                    // Automatic GPS Card
                    Material(
                      color: AppColors.darkGreenSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: isGpsActive
                              ? AppColors.primary.withValues(alpha: 0.6)
                              : AppColors.darkGreenBorder.withValues(
                                  alpha: 0.35,
                                ),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.my_location_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                        ),
                        title: const Text(
                          'استخدام الموقع الحالي تلقائياً (GPS)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        trailing: isGpsActive
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(
                                    alpha: 0.18,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'مفعّل',
                                  style: TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            : const Icon(
                                Icons.arrow_forward_ios,
                                size: 14,
                                color: AppColors.hint,
                              ),
                        onTap: () => _onUseGpsPressed(context),
                      ),
                    ),

                    // Search Bar
                    TextField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن دولة أو مدينة (عربي أو English)...',
                        hintStyle: const TextStyle(
                          color: AppColors.hint,
                          fontSize: 13,
                        ),
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: AppColors.hint,
                        ),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(
                                  Icons.clear_rounded,
                                  color: AppColors.hint,
                                  size: 18,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.darkSurface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.darkBorder,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.darkBorder,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(color: AppColors.darkBorder, height: 1),
              Expanded(
                child: _query.trim().isNotEmpty
                    ? _buildSearchResults(
                        context,
                        scrollController,
                        searchResults,
                        currentLocation,
                      )
                    : _buildCountryList(
                        context,
                        scrollController,
                        currentLocation,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchResults(
    BuildContext context,
    ScrollController scrollController,
    List<PresetLocationMatch> results,
    UserLocation? currentLocation,
  ) {
    if (results.isEmpty) {
      return const Center(
        child: Text(
          'لا توجد نتائج مطابقة',
          style: TextStyle(color: AppColors.hint, fontSize: 14),
        ),
      );
    }

    return ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: results.length,
      separatorBuilder: (_, _) =>
          const Divider(color: AppColors.darkBorder, height: 1),
      itemBuilder: (context, index) {
        final match = results[index];
        final isSelected = _isSelectedCity(
          currentLocation,
          match.country,
          match.city,
        );
        return ListTile(
          title: Text(
            '${match.city.nameAr}، ${match.country.nameAr}',
            style: TextStyle(
              color: isSelected ? AppColors.primary : Colors.white,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              fontSize: 15,
            ),
          ),
          subtitle: Text(
            '${match.city.nameEn}, ${match.country.nameEn}',
            style: const TextStyle(color: AppColors.hint, fontSize: 12),
          ),
          trailing: isSelected
              ? const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.primary,
                )
              : null,
          onTap: () => _onSelectCity(context, match.country, match.city),
        );
      },
    );
  }

  Widget _buildCountryList(
    BuildContext context,
    ScrollController scrollController,
    UserLocation? currentLocation,
  ) {
    return ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: PresetLocationsRepo.countries.length,
      separatorBuilder: (_, _) =>
          const Divider(color: AppColors.darkBorder, height: 1),
      itemBuilder: (context, index) {
        final country = PresetLocationsRepo.countries[index];
        final isCountrySelected =
            currentLocation?.source == LocationSource.manual &&
            (currentLocation?.countryCode == country.code ||
                currentLocation?.country == country.nameAr);

        return ExpansionTile(
          initiallyExpanded: isCountrySelected,
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: AppColors.primary,
          collapsedIconColor: AppColors.hint,
          title: Row(
            spacing: 8,
            children: [
              Flexible(
                child: Text(
                  country.nameAr,
                  style: TextStyle(
                    color: isCountrySelected ? AppColors.primary : Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                '(${country.cities.length})',
                style: const TextStyle(color: AppColors.hint, fontSize: 12),
              ),
            ],
          ),
          subtitle: Text(
            country.nameEn,
            style: const TextStyle(color: AppColors.hint, fontSize: 12),
          ),
          children: country.cities.map((city) {
            final isSelected = _isSelectedCity(currentLocation, country, city);
            return ListTile(
              contentPadding: const EdgeInsetsDirectional.only(
                start: 28,
                end: 16,
              ),
              title: Text(
                city.nameAr,
                style: TextStyle(
                  color: isSelected ? AppColors.primary : Colors.white,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                city.nameEn,
                style: const TextStyle(color: AppColors.hint, fontSize: 12),
              ),
              trailing: isSelected
                  ? const Icon(
                      Icons.check_circle_rounded,
                      color: AppColors.primary,
                      size: 20,
                    )
                  : null,
              onTap: () => _onSelectCity(context, country, city),
            );
          }).toList(),
        );
      },
    );
  }
}
