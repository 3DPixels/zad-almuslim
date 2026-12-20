import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/utils/enums.dart';

import '../../../data/models/dua_model.dart';
import 'azkar_list.dart';
import 'azkar_single.dart';
import 'completion_page.dart';
import 'controllers/pending_actions_controller.dart';
import 'cubits/azkar_cubit.dart';
import 'widgets/custom_tab_bar.dart';
import 'widgets/daily_progress_widget.dart';

/// Main screen hosting an azkar category's daily progress, List tab, and Single carousel tab.
class AzkarPage extends StatelessWidget {
  /// Display title shown in the collapsible header (e.g., `أذكار الصباح`).
  final String title;

  /// Ordered supplications belonging to this azkar category.
  final List<DuaModel> allSupplications;

  /// Time slot identifying the category and whether daily progress persists.
  final DuaTime duaTime;

  const AzkarPage({
    super.key,
    required this.allSupplications,
    required this.title,
    required this.duaTime,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AzkarCubit(initialSupplications: allSupplications, duaTime: duaTime),
      child: _AzkarPageBody(title: title),
    );
  }
}

class _AzkarPageBody extends StatefulWidget {
  /// Display title shown in the collapsible header.
  final String title;

  const _AzkarPageBody({required this.title});

  @override
  State<_AzkarPageBody> createState() => _AzkarPageBodyState();
}

class _AzkarPageBodyState extends State<_AzkarPageBody> {
  /// Active tab index (`0` = List view, `1` = Single carousel view).
  int _selectedIndex = 0;

  /// Last focused card index in `AzkarSingle`, preserved when toggling back and forth.
  int? _savedSingleIndex;

  /// Whether the title row in the header is currently collapsed during list scroll.
  bool _isTitleCollapsed = false;

  /// Guard preventing both double-pop and a competing `CompletionPage` replacement
  /// while flushing pending card actions during an explicit back navigation.
  bool _isPopping = false;

  /// Coordinates in-flight `DuaCard` exit animations so they commit before tab/filter/back transitions.
  final PendingActionsController _pendingActions = PendingActionsController();

  /// Switches between List (`0`) and Single (`1`) tabs, syncing state before transitioning.
  void _onTabSelected(int index) {
    if (_selectedIndex == index) return;

    if (_selectedIndex == 0) {
      // Leaving List tab: commit any mid-exit DuaCard animations so Single sees up-to-date state.
      _pendingActions.flushAll();
    } else if (_savedSingleIndex != null) {
      // Leaving Single tab: reset any temporary recount counter on the card being viewed.
      context.read<AzkarCubit>().resetRecount(_savedSingleIndex!);
    }

    setState(() {
      _selectedIndex = index;
      // Immediately expand the title on the same frame when entering Single carousel view.
      if (index == 1) {
        _isTitleCollapsed = false;
      }
    });
  }

  /// Collapses the header title when scrolling down in List view and expands on scroll up
  /// or when completing items shrinks the list below the scroll threshold.
  bool _onListScroll(ScrollNotification notification) {
    if (_selectedIndex != 0 || notification.metrics.axis != Axis.vertical) {
      return false;
    }

    final pixels = notification.metrics.pixels;
    final maxExtent = notification.metrics.maxScrollExtent;

    // Auto-expand the title if completing items shrank the list below the scroll threshold.
    if (_isTitleCollapsed && maxExtent <= 80) {
      setState(() => _isTitleCollapsed = false);
      return false;
    }

    if (notification is! ScrollUpdateNotification) {
      return false;
    }

    final delta = notification.scrollDelta ?? 0;

    if (!_isTitleCollapsed && delta > 4 && pixels > 24 && maxExtent > 80) {
      setState(() => _isTitleCollapsed = true);
    } else if (_isTitleCollapsed && (delta < -4 || pixels <= 8)) {
      setState(() => _isTitleCollapsed = false);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AzkarCubit, AzkarState>(
      // O(1) check with zero list allocations: trigger CompletionPage when the last unread item finishes.
      listenWhen: (previous, current) =>
          !_isPopping && previous.hasUnreadItems && !current.hasUnreadItems,
      listener: (context, state) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => CompletionPage(
              categoryTitle: widget.title,
              totalRead: state.totalCategoryReps,
              addedInSession: state.sessionRepsRead,
            ),
          ),
        );
      },
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop || _isPopping) return;
          _isPopping = true;
          _pendingActions.flushAll();
          final sessionReps = context.read<AzkarCubit>().state.sessionRepsRead;
          Navigator.of(context).pop(sessionReps);
        },
        child: Scaffold(
          backgroundColor: AppColors.darkGreenPageBG,
          body: Column(
            children: [
              // Shared Header (Title collapses on scroll; Progress & TabBar always stay visible)
              Container(
                decoration: BoxDecoration(
                  color: AppColors.darkGreenPageBG,
                  border: Border(
                    bottom: BorderSide(color: AppColors.primary.withValues(alpha: 0.15)),
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 16.0),
                    child: Column(
                      children: [
                        ClipRect(
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.bottomCenter,
                            heightFactor: _isTitleCollapsed ? 0.0 : 1.0,
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 180),
                              opacity: _isTitleCollapsed ? 0.0 : 1.0,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 8.0, bottom: 10.0),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Align(
                                        alignment: AlignmentDirectional.centerStart,
                                        child: BackButton(
                                          color: Colors.white,
                                          onPressed: () => Navigator.of(context).maybePop(),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 48.0),
                                        child: Text(
                                          widget.title,
                                          textAlign: TextAlign.center,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleSmall?.copyWith(color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(top: 6.0),
                          child: DailyProgressWidget(),
                        ),
                        const SizedBox(height: 16),
                        CustomTabBar(selectedIndex: _selectedIndex, onChanged: _onTabSelected),
                      ],
                    ),
                  ),
                ),
              ),

              // Body: mounts only the active tab with a Material horizontal shared-axis transition.
              // AzkarList preserves scroll via PageStorageKey; AzkarSingle restores via _savedSingleIndex.
              Expanded(
                child: PageTransitionSwitcher(
                  duration: const Duration(milliseconds: 260),
                  reverse: _selectedIndex == 0,
                  transitionBuilder: (child, primaryAnimation, secondaryAnimation) {
                    return SharedAxisTransition(
                      animation: primaryAnimation,
                      secondaryAnimation: secondaryAnimation,
                      transitionType: SharedAxisTransitionType.horizontal,
                      fillColor: Colors.transparent,
                      child: child,
                    );
                  },
                  child: _selectedIndex == 0
                      ? NotificationListener<ScrollNotification>(
                          onNotification: _onListScroll,
                          child: AzkarList(
                            pendingActions: _pendingActions,
                            onFilterChanged: () {
                              if (_isTitleCollapsed) {
                                setState(() => _isTitleCollapsed = false);
                              }
                            },
                          ),
                        )
                      : AzkarSingle(
                          initialIndex: _savedSingleIndex,
                          onIndexChanged: (index) => _savedSingleIndex = index,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
