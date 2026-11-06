import 'dart:async';

import 'package:flutter/material.dart';
import 'package:main_build/Models/achievement.dart';
import 'package:main_build/Views/main_app/stats/achievements_page.dart';
import 'package:main_build/data/achievement_service.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/Views/main_app/ai_chat_page.dart';
import 'package:main_build/Views/main_app/chat_history_page.dart';
import 'package:main_build/Views/main_app/home/home_page_content.dart';
import 'package:main_build/data/chat_session_service.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/Views/main_app/nutrition/nutrition_page_content.dart';
import 'package:main_build/Views/main_app/settings_page.dart';
import 'package:main_build/Views/main_app/stats/stats_page_content.dart';
import 'package:main_build/Views/main_app/stats/athlete_page.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/data/avatar_service.dart';
import 'package:main_build/Views/SharedWidgets/level_up_overlay.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:main_build/Views/main_app/workout/workout_page_content.dart';

// ─────────────────────────────────────────────
// Main Shell
// ─────────────────────────────────────────────
class MainShellPage extends StatefulWidget {
  final String? gender;
  final int? age;
  final double? weight;
  final String? weightUnit;
  final String? heightDisplay;
  final String? goal;
  final int? trainingDays;

  const MainShellPage({
    super.key,
    this.gender,
    this.age,
    this.weight,
    this.weightUnit,
    this.heightDisplay,
    this.goal,
    this.trainingDays,
  });

  @override
  State<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends State<MainShellPage> {
  int _index = 0;
  int _dayVersion = 0;
  bool _hasUnreadAiMessage = true;
  late final PageController _pageCtrl;

  StreamSubscription<List<AchievementDef>>? _unlockSub;
  StreamSubscription<LevelUp>? _levelUpSub;
  bool _levelUpShowing = false;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();
    // The shell stays mounted under every pushed page, and the messenger is
    // app-wide, so this shows wherever the user is when they unlock one.
    _unlockSub = AchievementService.unlockedStream.listen(_showUnlocked);
    _levelUpSub = AchievementService.levelUpStream.listen(_showLevelUp);
  }

  @override
  void dispose() {
    _unlockSub?.cancel();
    _levelUpSub?.cancel();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _showLevelUp(LevelUp levelUp) async {
    if (_levelUpShowing) return;
    _levelUpShowing = true;
    // Let the athlete page's XP orbs land / the workout summary appear first.
    await Future.delayed(const Duration(milliseconds: 900));
    if (mounted) await LevelUpOverlay.show(context, levelUp);
    _levelUpShowing = false;
  }

  void _showUnlocked(List<AchievementDef> defs) {
    if (!mounted || defs.isEmpty) return;
    final xp = defs.fold<int>(0, (sum, d) => sum + d.xp);
    final names = defs.map((d) => d.title).join(', ');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        content: Row(
          children: [
            const Icon(Icons.emoji_events_rounded, color: Color(0xFFf5c060)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${defs.length == 1 ? 'Achievement' : 'Achievements'} '
                'unlocked: $names  +$xp XP',
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'View',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AchievementsPage())),
        ),
      ),
    );
  }

  static const _navIcons = [
    Icons.home_filled,
    Icons.fitness_center,
    Icons.show_chart,
    Icons.apple,
  ];

  Future<void> _openAiChat() async {
    setState(() => _hasUnreadAiMessage = false);

    final showPicker = await ChatSessionService.shouldShowPicker();
    if (!mounted) return;

    if (showPicker) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatHistoryPage(
            gender: widget.gender,
            age: widget.age,
            weight: widget.weight,
            weightUnit: widget.weightUnit,
            heightDisplay: widget.heightDisplay,
            goal: widget.goal,
            trainingDays: widget.trainingDays,
          ),
        ),
      );
      return;
    }

    // Resume active session or start a new one
    ChatSession? session = await ChatSessionService.getActiveSession();
    if (!mounted) return;
    session ??= await ChatSessionService.createSession();
    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AiChatPage(
          sessionId: session!.id,
          gender: widget.gender,
          age: widget.age,
          weight: widget.weight,
          weightUnit: widget.weightUnit,
          heightDisplay: widget.heightDisplay,
          goal: widget.goal,
          trainingDays: widget.trainingDays,
        ),
      ),
    );
  }

  Future<void> _advanceTrackingDay() async {
    final nextDate = await DailyTrackingService.advanceToNextDay();
    MuscleRecoveryService.notifyClockChanged();
    if (!mounted) return;
    setState(() => _dayVersion++);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Tracking date advanced to ${nextDate.year}-'
          '${nextDate.month.toString().padLeft(2, '0')}-'
          '${nextDate.day.toString().padLeft(2, '0')}.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const _TopBar(),
                Expanded(
                  child: PageView(
                    key: ValueKey(_dayVersion),
                    controller: _pageCtrl,
                    onPageChanged: (i) => setState(() => _index = i),
                    children: [
                      const _KeepAlive(child: HomePageContent()),
                      const _KeepAlive(child: WorkoutPageContent()),
                      const _KeepAlive(child: StatsPageContent()),
                      const _KeepAlive(child: NutritionPageContent()),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: _DraggableChatBubble(
                hasUnread: _hasUnreadAiMessage,
                onTap: _openAiChat,
              ),
            ),
            Positioned(
              right: 14,
              bottom: 164,
              child: FloatingActionButton.small(
                heroTag: 'advance-tracking-day',
                tooltip: 'Advance tracking date',
                backgroundColor: context.colors.accent,
                foregroundColor: context.colors.background,
                onPressed: _advanceTrackingDay,
                child: const Icon(Icons.skip_next_rounded),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BottomNav(
        currentIndex: _index,
        icons: _navIcons,
        onTap: (i) => _pageCtrl.animateToPage(
          i,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOut,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// AI Chat Bubble
// ─────────────────────────────────────────────
class _AiChatBubble extends StatefulWidget {
  final bool hasUnread;
  final VoidCallback onTap;

  const _AiChatBubble({required this.hasUnread, required this.onTap});

  @override
  State<_AiChatBubble> createState() => _AiChatBubbleState();
}

class _AiChatBubbleState extends State<_AiChatBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeCtrl;
  late final Animation<double> _rotateAnim;
  late final Animation<double> _scaleAnim;
  bool _loopActive = false;

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    // Damped rotation wobble — wide at first, decays to zero like a ringing bell
    _rotateAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -0.30), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -0.30, end: 0.30), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.30, end: -0.22), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -0.22, end: 0.22), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.22, end: -0.12), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -0.12, end: 0.12), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 0.12, end: 0.0), weight: 1),
    ]).animate(_shakeCtrl);

    // Quick scale pop at the start of each ring, then settles at 1.0
    _scaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.18), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 1.18, end: 1.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.0), weight: 9),
    ]).animate(_shakeCtrl);

    if (widget.hasUnread) _startLoop();
  }

  @override
  void didUpdateWidget(_AiChatBubble old) {
    super.didUpdateWidget(old);
    if (!old.hasUnread && widget.hasUnread) {
      _startLoop();
    } else if (old.hasUnread && !widget.hasUnread) {
      _shakeCtrl.stop();
      _shakeCtrl.value = 0;
    }
  }

  Future<void> _startLoop() async {
    if (_loopActive) return;
    _loopActive = true;
    await Future.delayed(const Duration(milliseconds: 600));
    while (mounted && widget.hasUnread) {
      _shakeCtrl.forward(from: 0); // fire-and-forget; delay handles timing
      await Future.delayed(
        const Duration(milliseconds: 4000),
      ); // 700ms anim + 3.3s pause
    }
    _loopActive = false;
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shakeCtrl,
      builder: (_, child) => Transform.scale(
        scale: _scaleAnim.value,
        child: Transform.rotate(angle: _rotateAnim.value, child: child),
      ),
      child: Container(
        width: 58,
        height: 58,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [AppTheme.accent, AppTheme.accent_2],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x662979FF),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Image.asset('assets/img/bot.png'),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Draggable AI Chat Bubble Wrapper
// ─────────────────────────────────────────────
class _DraggableChatBubble extends StatefulWidget {
  final bool hasUnread;
  final VoidCallback onTap;
  const _DraggableChatBubble({required this.hasUnread, required this.onTap});

  @override
  State<_DraggableChatBubble> createState() => _DraggableChatBubbleState();
}

class _DraggableChatBubbleState extends State<_DraggableChatBubble> {
  Offset _pos = Offset.zero;
  bool _initialized = false;
  bool _snapping = false;
  bool _dragging = false;

  static const double _size = 58.0;
  static const double _edgePad = 14.0;
  static const double _bottomPad = 92.0; // keeps bubble above bottom nav

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        if (!_initialized) {
          _pos = Offset(w - _size - _edgePad, h - _size - _bottomPad);
          _initialized = true;
        }

        return Stack(
          children: [
            AnimatedPositioned(
              duration: _snapping
                  ? const Duration(milliseconds: 320)
                  : Duration.zero,
              curve: Curves.easeOutBack,
              left: _pos.dx,
              top: _pos.dy,
              width: _size,
              height: _size,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => setState(() {
                  _snapping = false;
                  _dragging = true;
                }),
                onPanUpdate: (d) => setState(() {
                  _pos = Offset(
                    (_pos.dx + d.delta.dx).clamp(
                      _edgePad,
                      w - _size - _edgePad,
                    ),
                    (_pos.dy + d.delta.dy).clamp(
                      _edgePad,
                      h - _size - _bottomPad,
                    ),
                  );
                }),
                onPanEnd: (_) {
                  final snapX = _pos.dx + _size / 2 < w / 2
                      ? _edgePad
                      : w - _size - _edgePad;
                  setState(() {
                    _snapping = true;
                    _dragging = false;
                    _pos = Offset(snapX, _pos.dy);
                  });
                },
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 120),
                  opacity: _dragging ? 0.82 : 1.0,
                  child: AnimatedScale(
                    duration: const Duration(milliseconds: 120),
                    scale: _dragging ? 0.9 : 1.0,
                    child: _AiChatBubble(
                      hasUnread: widget.hasUnread,
                      onTap: widget.onTap,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─────────────────────────────────────────────
// Top Bar
// ─────────────────────────────────────────────
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 8, 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Image.asset(
            'assets/img/logo.png',
            width: 110,
          ),
          Row(
            children: [
              // Avatar — opens the profile snapshot sheet
              GestureDetector(
                onTap: () => _showProfileSheet(context),
                child: const _Avatar(size: 34, iconSize: 18),
              ),

              const SizedBox(width: 10),

              // Settings button
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: IconButton(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.settings_outlined,
                    color: c.textMuted,
                    size: 18,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsPage()),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showProfileSheet(BuildContext context) {
    final c = context.colors;

    showModalBottomSheet(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => AnimatedBuilder(
        animation: UserProvider.instance,
        builder: (sheetContext, _) {
          final profile = UserProvider.instance.userProfile;
          final name = profile?.fullName.isNotEmpty == true
              ? profile!.fullName
              : 'Ash';
          final goal = profile?.goal ?? 'Set your goal in onboarding';
          final weight = profile?.weight != null
              ? '${profile!.weight!.toStringAsFixed(1)} ${profile.weightUnit ?? 'kg'}'
              : 'Add your current weight';

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 20),
                _EditableAvatar(userId: profile?.userId),
                const SizedBox(height: 12),
                Text(
                  name,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  decoration: BoxDecoration(
                    color: c.surfaceRaised,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    children: [
                      _ProfileRow(
                        icon: Icons.flag_outlined,
                        label: 'Goal',
                        value: goal,
                      ),
                      Divider(height: 1, color: c.border),
                      _ProfileRow(
                        icon: Icons.monitor_weight_outlined,
                        label: 'Current Weight',
                        value: weight,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      openAthleteProfile(context);
                    },
                    child: const Text('View Athlete Profile'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.size, required this.iconSize});

  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Uint8List?>(
      valueListenable: AvatarService.avatar,
      builder: (context, bytes, _) => Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.accent, AppTheme.accent.withValues(alpha: 0.6)],
          ),
        ),
        alignment: Alignment.center,
        child: bytes != null
            ? Image.memory(
                bytes,
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            // Black in both modes — accent is always light enough
            : Icon(Icons.person, size: iconSize, color: Colors.black),
      ),
    );
  }
}

// Avatar with an edit badge; tapping it lets the user pick or remove a photo.
class _EditableAvatar extends StatelessWidget {
  const _EditableAvatar({required this.userId});

  final String? userId;

  Future<void> _pickPhoto(BuildContext context) async {
    final id = userId;
    if (id == null) return;
    final xfile = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (xfile == null) return;
    await AvatarService.save(id, await xfile.readAsBytes());
  }

  void _showOptions(BuildContext context) {
    final c = context.colors;
    if (userId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No profile loaded yet.')));
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (optionsContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: c.accent),
                title: Text(
                  'Choose from gallery',
                  style: TextStyle(color: c.textPrimary),
                ),
                onTap: () {
                  Navigator.pop(optionsContext);
                  _pickPhoto(context);
                },
              ),
              if (AvatarService.avatar.value != null)
                ListTile(
                  leading: const Icon(
                    Icons.delete_outline,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    'Remove photo',
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () {
                    Navigator.pop(optionsContext);
                    AvatarService.remove(userId!);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: () => _showOptions(context),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const _Avatar(size: 72, iconSize: 36),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: c.accent,
                shape: BoxShape.circle,
                border: Border.all(color: c.surface, width: 2),
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                size: 13,
                color: Colors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: c.accent, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: c.textMuted, fontSize: 12)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Bottom Navigation
// ─────────────────────────────────────────────
class _BottomNav extends StatelessWidget {
  const _BottomNav({
    required this.currentIndex,
    required this.icons,
    required this.onTap,
  });

  final int currentIndex;
  final List<IconData> icons;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      height: 74,
      decoration: BoxDecoration(
        color: c.navigationBar,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        border: Border(top: BorderSide(color: c.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(
          icons.length,
          (i) => _NavItem(
            icon: icons[i],
            isActive: currentIndex == i,
            onTap: () => onTap(i),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? c.surfaceRaised : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: isActive ? 26 : 22,
              color: isActive ? c.accent : c.textMuted,
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 4,
              height: 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive ? c.accent : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Reusable Design Components
// ─────────────────────────────────────────────

/// Standard surface card — adapts to dark/light via CorelyColors.
class FitCard extends StatelessWidget {
  const FitCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 16,
    this.accentBorder = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final double borderRadius;
  final bool accentBorder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: accentBorder ? c.accent : c.border,
          width: accentBorder ? 1.5 : 1,
        ),
      ),
      child: child,
    );
  }
}

/// Accent-filled streak card — intentionally always yellow, ignore theme.
/// Use this for the daily streak widget only.
class FitAccentCard extends StatelessWidget {
  const FitAccentCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 16,
  });

  final Widget child;
  final EdgeInsets padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    // Deliberately NOT reading context.colors — this card is always the
    // brand accent colour regardless of dark/light mode (streak card).
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppTheme.accent,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: child,
    );
  }
}

/// Uppercase muted section label.
class FitSectionLabel extends StatelessWidget {
  const FitSectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: c.textMuted,
        letterSpacing: 1.5,
      ),
    );
  }
}

/// Bold page header — uses theme textPrimary.
class FitPageHeader extends StatelessWidget {
  const FitPageHeader(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.displayMedium?.copyWith(letterSpacing: 1.5),
    );
  }
}

/// Slim accent-coloured progress bar.
class FitProgressBar extends StatelessWidget {
  const FitProgressBar({super.key, required this.value, this.height = 5});
  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: c.border,
        valueColor: AlwaysStoppedAnimation<Color>(c.accent),
      ),
    );
  }
}

/// Full-width primary CTA button.
class FitButton extends StatelessWidget {
  const FitButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        // Inherits ElevatedButtonThemeData; only override shape/padding here.
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Keep-alive wrapper for PageView children
// ─────────────────────────────────────────────
class _KeepAlive extends StatefulWidget {
  final Widget child;
  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
