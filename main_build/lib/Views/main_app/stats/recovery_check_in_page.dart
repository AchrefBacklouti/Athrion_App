import 'package:flutter/material.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/data/muscle_recovery_service.dart';
import 'package:main_build/data/recovery_ai_service.dart';

/// Daily recovery check-in: sleep, alcohol, stress and per-muscle
/// soreness, sent to [RecoveryAiService] to adjust the calculated recovery.
class RecoveryCheckInPage extends StatefulWidget {
  const RecoveryCheckInPage({super.key});

  @override
  State<RecoveryCheckInPage> createState() => _RecoveryCheckInPageState();
}

class _RecoveryCheckInPageState extends State<RecoveryCheckInPage> {
  double _sleepHours = 7.5;
  AlcoholLevel _alcohol = AlcoholLevel.none;
  int _stress = 2;
  final Map<MuscleGroup, int> _soreness = {};
  final _notes = TextEditingController();

  bool _submitting = false;
  List<RecoveryAdjustment>? _result;

  // Muscles still recovering, least recovered first.
  late final List<MuscleRecoveryState> _muscles =
      MuscleRecoveryService.allStates().values
          .where((s) => s.baseRecovery < 100)
          .toList()
        ..sort((a, b) => a.recovery.compareTo(b.recovery));

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final result = await RecoveryAiService.adjust(
        RecoveryCheckIn(
          sleepHours: _sleepHours,
          alcohol: _alcohol,
          stress: _stress,
          soreness: Map.of(_soreness),
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        ),
      );
      if (!mounted) return;
      setState(() => _result = result);
    } catch (e) {
      debugPrint('Recovery check-in failed: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Couldn\'t reach the recovery coach. Try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        title: const Text('Recovery check-in'),
      ),
      body: SafeArea(
        child: _muscles.isEmpty
            ? _empty(context)
            : _result != null
            ? _resultView(context, _result!)
            : _form(context),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'No muscles are recovering right now. Finish a workout and check '
          'in the next day.',
          textAlign: TextAlign.center,
          style: TextStyle(color: c.textSecondary, fontSize: 14),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          'A few quick questions so your recovery estimate reflects how you '
          'actually feel today.',
          style: TextStyle(color: c.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 16),
        _Section(
          title: 'Sleep last night',
          trailing: '${_sleepHours.toStringAsFixed(1)} h',
          child: Slider(
            value: _sleepHours,
            min: 3,
            max: 12,
            divisions: 18,
            activeColor: c.accent,
            onChanged: (v) => setState(() => _sleepHours = v),
          ),
        ),
        _Section(
          title: 'Alcohol in the last 24h',
          child: Wrap(
            spacing: 8,
            children: [
              for (final (level, label) in [
                (AlcoholLevel.none, 'None'),
                (AlcoholLevel.light, '1–2 drinks'),
                (AlcoholLevel.heavy, '3+ drinks'),
              ])
                _Choice(
                  label: label,
                  selected: _alcohol == level,
                  onTap: () => setState(() => _alcohol = level),
                ),
            ],
          ),
        ),
        _Section(
          title: 'Stress',
          trailing: const [
            '',
            'Relaxed',
            'Calm',
            'Normal',
            'High',
            'Very high',
          ][_stress],
          child: _Scale(
            value: _stress,
            color: c.accent,
            onChanged: (v) => setState(() => _stress = v),
          ),
        ),
        _Section(
          title: 'How sore is each muscle?',
          subtitle: '1 = not sore, 5 = very sore. Skip any you\'re unsure of.',
          child: Column(
            children: [
              for (final s in _muscles)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${s.muscle.label} · ${s.recovery.round()}%',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _Scale(
                        value: _soreness[s.muscle] ?? 0,
                        color: const Color(0xFFE53935),
                        onChanged: (v) => setState(() {
                          // Tapping the selected value again clears it.
                          if (_soreness[s.muscle] == v) {
                            _soreness.remove(s.muscle);
                          } else {
                            _soreness[s.muscle] = v;
                          }
                        }),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _Section(
          title: 'Anything else? (optional)',
          child: TextField(
            controller: _notes,
            maxLines: 2,
            style: TextStyle(color: c.textPrimary),
            decoration: InputDecoration(
              hintText: 'e.g. long shift on my feet, skipped dinner',
              hintStyle: TextStyle(color: c.textMuted, fontSize: 13),
              filled: true,
              fillColor: c.inputFill,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: c.border),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: ElevatedButton(
            onPressed: _submitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: c.accent,
              foregroundColor: c.background,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _submitting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: c.background,
                    ),
                  )
                : const Text(
                    'Get recovery verdict',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _resultView(BuildContext context, List<RecoveryAdjustment> result) {
    final c = context.colors;
    final after = MuscleRecoveryService.allStates();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          'Your recovery is updated',
          style: TextStyle(
            color: c.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (result.isEmpty)
          Text(
            'No changes — your recovery is on track with the estimate.',
            style: TextStyle(color: c.textSecondary, fontSize: 14),
          ),
        for (final a in result)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        a.muscle.label,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${a.points > 0 ? '+' : ''}${a.points.round()} pts'
                      '${after[a.muscle] != null ? ' · now ${after[a.muscle]!.recovery.round()}%' : ''}',
                      style: TextStyle(
                        color: a.points < 0
                            ? const Color(0xFFE53935)
                            : a.points > 0
                            ? const Color(0xFF4CAF50)
                            : c.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                if (a.reason.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    a.reason,
                    style: TextStyle(color: c.textSecondary, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? trailing;
  final Widget child;
  const _Section({
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: TextStyle(
                    color: c.accent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: TextStyle(color: c.textMuted, fontSize: 12)),
          ],
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? c.accentSoft : c.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? c.accent.withValues(alpha: 0.6) : c.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? c.accent : c.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

/// Five tappable dots, 1–5. [value] 0 means none selected.
class _Scale extends StatelessWidget {
  final int value;
  final Color color;
  final ValueChanged<int> onChanged;
  const _Scale({
    required this.value,
    required this.color,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= value ? color : c.surface,
                  border: Border.all(color: i <= value ? color : c.border),
                ),
                child: Text(
                  '$i',
                  style: TextStyle(
                    color: i <= value ? Colors.white : c.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
