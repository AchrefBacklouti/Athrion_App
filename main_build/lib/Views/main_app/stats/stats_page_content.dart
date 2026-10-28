import 'package:flutter/material.dart';
import 'package:main_build/Controllers/user_provider.dart';
import 'package:main_build/data/supabase_service.dart';
import 'package:main_build/Theme/theme_scope.dart';
import 'athlete_page.dart';
import 'trend_detail_page.dart';
import 'fitness_overview_page.dart';
import 'package:main_build/theme/app_theme.dart';

// ─────────────────────────────────────────────
// Stats page
// ─────────────────────────────────────────────
class StatsPageContent extends StatefulWidget {
  const StatsPageContent({super.key});
  @override
  State<StatsPageContent> createState() => _StatsPageContentState();
}

class _StatsPageContentState extends State<StatsPageContent> {
  void _openTrendDetail({
    required String title,
    required String unit,
    required Color accentColor,
    required IconData icon,
  }) {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, a, __) => TrendDetailPage(
          title: title,
          unit: unit,
          accentColor: accentColor,
          icon: icon,
        ),
        transitionsBuilder: (_, a, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 380),
      ),
    );
  }

  void _openFitnessOverview() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, a, __) => const FitnessOverviewPage(),
        transitionsBuilder: (_, a, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 380),
      ),
    );
  }

  void _openAthleteProfile() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (_, a, __) => const AthleteProfilePage(
          athleteName: 'Ash',
          athleteSubtitle: 'Rookie Athlete',
          level: 107,
          currentXp: 4455,
          maxXp: 5900,
        ),
        transitionsBuilder: (_, a, __, child) => SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
        transitionDuration: const Duration(milliseconds: 380),
      ),
    );
  }

  Future<void> _showAddWeightEntryDialog() async {
    final profile = UserProvider.instance.userProfile;
    if (profile == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No profile loaded yet.')));
      return;
    }

    final weightCtrl = TextEditingController(
      text: profile.weight?.toStringAsFixed(1) ?? '',
    );
    DateTime selectedDate = DateTime.now();

    final shouldAdd = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: const Text('Add test weight entry'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Weight'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Date: ${selectedDate.toLocal().toString().split(' ').first}',
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: dialogContext,
                            initialDate: selectedDate,
                            firstDate: DateTime(1900),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setDialogState(() => selectedDate = picked);
                          }
                        },
                        child: const Text('Pick date'),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Add'),
                ),
              ],
            );
          },
        );
      },
    );

    if (shouldAdd != true || !mounted) return;

    final parsedWeight = double.tryParse(weightCtrl.text.trim());
    if (parsedWeight == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a valid weight.')));
      return;
    }

    await SupabaseService.addLocalWeightRecord(
      userId: profile.userId,
      weight: parsedWeight,
      weightUnit: profile.weightUnit ?? 'kg',
      recordedAt: selectedDate,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Test weight entry added.')));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ThemeScope.of(
      context,
    ); // depend directly on ThemeProvider so toggleTheme() forces rebuild
    final c = context.colors;

    return AnimatedBuilder(
      animation: UserProvider.instance,
      builder: (context, _) {
        final profile = UserProvider.instance.userProfile;
        final weightText = profile?.weight != null
            ? '${profile!.weight!.toStringAsFixed(1)} ${profile.weightUnit ?? 'kg'}'
            : 'Add your current weight';
        final goalText = profile?.goal ?? 'Set your goal in onboarding';
        final nameText = profile?.fullName.isNotEmpty == true
            ? profile!.fullName
            : 'Ash';

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHunterCard(context, nameText: nameText, goalText: goalText),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 24),
                    _TrendCard(
                      themeColors: c,
                      title: 'Fitness Overview',
                      trend: 'See how your muscles are doing',
                      icon: Icons.accessibility_new_rounded,
                      accentColor: const Color(0xFF26A69A),
                      onTap: _openFitnessOverview,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.surfaceRaised,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Profile Snapshot',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Name: $nameText',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Goal: $goalText',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Current Weight: $weightText',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Trends',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: _showAddWeightEntryDialog,
                        icon: const Icon(Icons.add),
                        label: const Text('Add test weight entry'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _TrendCard(
                      themeColors: c,
                      title: 'Strength',
                      trend: '+8% last month',
                      icon: Icons.trending_up,
                      unit: 'kg',
                      accentColor: const Color(0xFF4CAF50),
                      onTap: () => _openTrendDetail(
                        title: 'Strength',
                        unit: 'kg',
                        accentColor: const Color(0xFF4CAF50),
                        icon: Icons.trending_up,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _TrendCard(
                      themeColors: c,
                      title: 'Bodyweight',
                      trend: profile?.weight != null
                          ? 'Current: ${profile!.weight!.toStringAsFixed(1)} ${profile.weightUnit ?? 'kg'}'
                          : '-1.2 kg over 4 weeks',
                      icon: Icons.monitor_weight,
                      unit: 'kg',
                      accentColor: const Color(0xFFFF9800),
                      onTap: () => _openTrendDetail(
                        title: 'Bodyweight',
                        unit: 'kg',
                        accentColor: const Color(0xFFFF9800),
                        icon: Icons.monitor_weight,
                      ),
                    ),
                    const SizedBox(height: 28),
                    _ProgressList(),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHunterCard(
    BuildContext context, {
    required String nameText,
    required String goalText,
  }) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 22),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '[ HUNTER STATUS ]',
                style: TextStyle(
                  color: c.textMuted,
                  fontSize: 9,
                  letterSpacing: 2,
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 6),
              Text(
                nameText,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
              Text(
                goalText,
                style: TextStyle(color: c.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: c.accent.withValues(alpha: 0.4)),
                ),
                child: Text(
                  'USER PROFILE',
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'LIVE DATA',
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                  Text(
                    'Synced from account',
                    style: TextStyle(color: c.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
          Positioned(
            top: 0,
            right: 0,
            child: GestureDetector(
              onTap: _openAthleteProfile,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.accent, width: 2),
                  color: c.accentSoft,
                ),
                child: Center(
                  child: Text(
                    'A',
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Shared widgets
// ─────────────────────────────────────────────
class _TrendCard extends StatelessWidget {
  final String title, trend, unit;
  final Color accentColor;
  final IconData icon;
  final VoidCallback? onTap;
  final CorelyColors? themeColors;
  const _TrendCard({
    required this.title,
    required this.trend,
    required this.icon,
    this.unit = '',
    this.accentColor = Colors.blue,
    this.onTap,
    this.themeColors,
  });

  @override
  Widget build(BuildContext context) {
    final c = themeColors ?? context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surfaceRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: onTap != null
                ? accentColor.withValues(alpha: 0.4)
                : c.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accentColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    trend,
                    style: TextStyle(color: c.textSecondary, fontSize: 14),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.chevron_right,
                color: accentColor.withValues(alpha: 0.7),
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgressList extends StatelessWidget {
  const _ProgressList();
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recent Progress',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            border: Border.all(color: c.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              _ProgressRow(label: 'Bench press', value: '+5 kg', trend: 'Up'),
              _ProgressRow(label: 'Squat', value: '+7 kg', trend: 'Up'),
              _ProgressRow(label: 'Deadlift', value: '+4 kg', trend: 'Up'),
              _ProgressRow(
                label: 'Pull-ups',
                value: '+3 reps',
                trend: 'Steady',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProgressRow extends StatelessWidget {
  final String label, value, trend;
  const _ProgressRow({
    required this.label,
    required this.value,
    required this.trend,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isUp = trend == 'Up';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.border, width: 0.5)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF4CAF50),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          Row(
            children: [
              Icon(
                isUp ? Icons.arrow_upward : Icons.remove,
                color: isUp ? const Color(0xFF4CAF50) : const Color(0xFFFF9800),
                size: 16,
              ),
              const SizedBox(width: 6),
              Text(
                trend,
                style: TextStyle(color: c.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
