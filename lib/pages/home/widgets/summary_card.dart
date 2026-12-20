import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/home/cubits/prayer_times_cubit.dart';
import 'package:project_azkar/pages/home/widgets/prayer_time.dart';
import 'package:project_azkar/pages/home/widgets/time_remaining_container.dart';

import '../../../extensions/date_time_extensions.dart';
import '../../../utils/app_colors.dart';
import '../../../widgets/location_picker_sheet.dart';
import '../../settings/cubits/settings_cubit.dart';

class SummaryCard extends StatefulWidget {
  const SummaryCard({super.key});

  @override
  State<SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends State<SummaryCard> {
  final ScrollController _scrollController = ScrollController();
  // Keys for each prayer item so we can center the active prayer accurately
  // regardless of how large the text/display size is.
  final Map<int, GlobalKey> _prayerKeys = {};

  GlobalKey _keyForIndex(int index) =>
      _prayerKeys.putIfAbsent(index, () => GlobalKey());

  void _scrollToCurrentPrayer(int index) {
    if (index == -1) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final renderObject = _prayerKeys[index]?.currentContext?.findRenderObject();
      if (renderObject != null) {
        // Scroll ONLY the inner horizontal prayer strip so MainPage's outer PageView is never pulled back to Home.
        _scrollController.position.ensureVisible(
          renderObject,
          alignment: 0.5,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final initialIndex = context.read<PrayerTimesCubit>().state.currentPrayerIndex;
    if (initialIndex != -1) {
      _scrollToCurrentPrayer(initialIndex);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 1. Read screen width (shrinks when OS Display Size increases, e.g., 411 -> 320)
    final double screenWidth = MediaQuery.sizeOf(context).width;
    // 2. Read current text scale factor (1.0 is default, > 1.0 means OS Font Size increased)
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);

    // 3. Calculate how cramped the screen is by dividing width by textScale:
    final double effectiveSpace = screenWidth / textScale;

    // Stage 1/2: If space is getting tight (< 345), scale down location/date font slightly (0.85x)
    final double fontMultiplier = effectiveSpace < 345 ? 0.85 : 1.0;

    // Stage 3: If space is very tight (< 305), switch from Row to Column layout!
    final bool useColumnLayout = effectiveSpace < 305;

    final hijriOffset = context.select(
      (SettingsCubit cubit) => cubit.state.hijriOffset,
    );

    return BlocConsumer<PrayerTimesCubit, PrayerTimesState>(
      listenWhen: (previous, current) =>
          current.currentPrayerIndex != -1 &&
          previous.currentPrayerIndex != current.currentPrayerIndex,
      listener: (context, state) => _scrollToCurrentPrayer(state.currentPrayerIndex),
      builder: (context, state) {
        final locationStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontSize: 22 * fontMultiplier,
        );

        final hijriStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Colors.white70,
          fontSize: 16 * fontMultiplier,
        );

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Material(
            color: const Color(0xFF1A2A1F), // solid base color
            borderRadius: BorderRadius.circular(16),
            elevation: 3,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppColors.darkGreenPageBG.withValues(alpha: .8),
                    AppColors.darkGreenPageBG.withValues(alpha: .4),
                    AppColors.darkGreenPageBG.withAlpha(0),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: state.location == null
                  ? _EmptyLocationContent(
                      state: state,
                      locationStyle: locationStyle,
                      hijriStyle: hijriStyle,
                      hijriOffset: hijriOffset,
                      textScale: textScale,
                    )
                  : _ResolvedSummaryContent(
                      state: state,
                      useColumnLayout: useColumnLayout,
                      locationStyle: locationStyle,
                      hijriStyle: hijriStyle,
                      hijriOffset: hijriOffset,
                      textScale: textScale,
                      scrollController: _scrollController,
                      keyForIndex: _keyForIndex,
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _ResolvedSummaryContent extends StatelessWidget {
  final PrayerTimesState state;
  final bool useColumnLayout;
  final TextStyle? locationStyle;
  final TextStyle? hijriStyle;
  final int hijriOffset;
  final double textScale;
  final ScrollController scrollController;
  final GlobalKey Function(int index) keyForIndex;

  const _ResolvedSummaryContent({
    required this.state,
    required this.useColumnLayout,
    required this.locationStyle,
    required this.hijriStyle,
    required this.hijriOffset,
    required this.textScale,
    required this.scrollController,
    required this.keyForIndex,
  });

  @override
  Widget build(BuildContext context) {
    final timerWidget = TimeRemainingContainer(
      targetTime: state.timerTarget,
      isPostAdhan: state.isPostAdhan,
      onTimerComplete: () {
        context.read<PrayerTimesCubit>().calculatePrayers();
      },
    );

    return Column(
      spacing: 16,
      children: [
        // HEADER: Switches between Column and Row
        if (useColumnLayout)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              timerWidget,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Expanded(
                    child: _buildLocationRow(
                      context: context,
                      state: state,
                      style: hijriStyle!.copyWith(color: AppColors.primary),
                      textScale: textScale,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      DateTime.now().toHijriString(offsetDays: hijriOffset),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: hijriStyle,
                    ),
                  ),
                ],
              ),
            ],
          )
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 5,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 6,
                    children: [
                      _buildLocationRow(
                        context: context,
                        state: state,
                        style: locationStyle,
                        textScale: textScale,
                      ),
                      Text(
                        DateTime.now().toHijriString(offsetDays: hijriOffset),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: hijriStyle,
                      ),
                    ],
                  ),
                ),
                timerWidget,
              ],
            ),
          ),

        // PRAYERS LIST
        if (state.prayers.isNotEmpty)
          SingleChildScrollView(
            controller: scrollController,
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 28,
              children: List.generate(state.prayers.length, (index) {
                final prayer = state.prayers[index];
                return KeyedSubtree(
                  key: keyForIndex(index),
                  child: PrayerTime(
                    passed: prayer.isPassed,
                    currentPrayer: prayer.isCurrent,
                    prayer: prayer.name,
                    prayerTime: prayer.timeString,
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _EmptyLocationContent extends StatelessWidget {
  final PrayerTimesState state;
  final TextStyle? locationStyle;
  final TextStyle? hijriStyle;
  final int hijriOffset;
  final double textScale;

  const _EmptyLocationContent({
    required this.state,
    required this.locationStyle,
    required this.hijriStyle,
    required this.hijriOffset,
    required this.textScale,
  });

  @override
  Widget build(BuildContext context) {
    final bool isFetching =
        state.locationStatus == LocationStatus.initial ||
        state.locationStatus == LocationStatus.loading;
    final bool isAwaitingSetup = state.locationStatus == LocationStatus.awaitingSetup;
    final double iconSize = 18.0 * textScale;

    final String actionLabel;
    final VoidCallback onAction;
    if (isAwaitingSetup) {
      actionLabel = 'تحديد عبر GPS';
      onAction = () => context.read<PrayerTimesCubit>().useGpsLocation();
    } else if (state.locationStatus == LocationStatus.serviceDisabled) {
      actionLabel = 'تفعيل خدمة الموقع';
      onAction = () => Geolocator.openLocationSettings();
    } else if (state.locationStatus ==
        LocationStatus.permissionPermanentlyDenied) {
      actionLabel = 'فتح الإعدادات';
      onAction = () => Geolocator.openAppSettings();
    } else {
      actionLabel = 'إعادة المحاولة';
      onAction = () => context.read<PrayerTimesCubit>().useGpsLocation();
    }

    final Color statusColor = (isFetching || isAwaitingSetup) ? AppColors.primary : Colors.orange;
    final String titleText = isFetching
        ? 'جاري تحديد الموقع...'
        : (isAwaitingSetup ? 'حدد موقعك لعرض المواقيت' : 'لم يتم تحديد الموقع');
    final String subtitleText = isFetching
        ? 'سيتم عرض مواقيت الصلاة فور تحديد موقعك'
        : switch (state.locationStatus) {
            LocationStatus.awaitingSetup =>
              'اسمح بتحديد موقعك تلقائياً أو اختر مدينتك يدوياً لحساب مواقيت الصلاة بدقة',
            LocationStatus.serviceDisabled =>
              'يرجى تفعيل خدمة الموقع لحساب مواقيت الصلاة بدقة، أو اسحب للأسفل للتحديث',
            LocationStatus.permissionDenied || LocationStatus.permissionPermanentlyDenied =>
              'يرجى السماح بصلاحية الموقع لحساب مواقيت الصلاة بدقة، أو اسحب للأسفل للتحديث',
            _ =>
              'تعذر تحديد موقعك تلقائياً، اسحب للأسفل لإعادة المحاولة أو اختر مدينتك يدوياً',
          };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Row(
          spacing: 8,
          children: [
            Flexible(
              child: Text(
                titleText,
                style: locationStyle?.copyWith(color: statusColor),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isFetching)
              SizedBox(
                height: iconSize * 0.8,
                width: iconSize * 0.8,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.green,
                ),
              )
            else
              Icon(
                isAwaitingSetup ? Icons.location_on_outlined : Icons.location_off_outlined,
                size: iconSize,
                color: statusColor,
              ),
          ],
        ),
        Text(
          DateTime.now().toHijriString(offsetDays: hijriOffset),
          style: hijriStyle,
        ),
        Text(
          subtitleText,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
        ),
        if (!isFetching)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                ),
                onPressed: onAction,
                icon: const Icon(Icons.my_location_rounded, size: 18),
                label: Text(actionLabel),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.6),
                  ),
                ),
                onPressed: () => LocationPickerSheet.show(context),
                icon: const Icon(
                  Icons.edit_location_alt_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                label: const Text('اختيار المدينة يدوياً'),
              ),
            ],
          ),
      ],
    );
  }
}

Widget _buildLocationRow({
  required BuildContext context,
  required PrayerTimesState state,
  required TextStyle? style,
  required double textScale,
}) {
  final location = state.location!;
  // Base size is 18, scaled up with our global textScale
  final double pinIconSize = 18.0 * textScale;

  final bool isErrorStatus =
      state.locationStatus == LocationStatus.serviceDisabled ||
      state.locationStatus == LocationStatus.permissionDenied ||
      state.locationStatus == LocationStatus.permissionPermanentlyDenied ||
      state.locationStatus == LocationStatus.error;

  Widget statusIndicator;
  if (state.locationStatus == LocationStatus.loading) {
    statusIndicator = Padding(
      padding: const EdgeInsets.only(right: 5.0),
      child: SizedBox(
        height: pinIconSize * 0.8,
        width: pinIconSize * 0.8,
        child: const CircularProgressIndicator(
          strokeWidth: 2,
          color: Colors.green,
        ),
      ),
    );
  } else if (location.source == LocationSource.manual) {
    statusIndicator = Icon(
      Icons.edit_location_alt_outlined,
      size: pinIconSize,
      color: Theme.of(context).colorScheme.primary,
    );
  } else if (isErrorStatus) {
    statusIndicator = Icon(
      Icons.location_off_outlined,
      size: pinIconSize,
      color: Colors.orange,
    );
  } else {
    statusIndicator = Icon(
      Icons.location_on,
      size: pinIconSize,
      color: Theme.of(context).colorScheme.primary,
    );
  }

  return InkWell(
    onTap: () => LocationPickerSheet.show(context),
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
      child: Wrap(
        spacing: 4,
        runSpacing: 8,
        children: [
          Text(
            '${location.city}، ',
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Flexible(
                child: Text(
                  location.country,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
              statusIndicator,
            ],
          ),
        ],
      ),
    ),
  );
}
