import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:main_build/data/daily_tracking_service.dart';
import 'package:main_build/data/weight_log_service.dart';

/// How far back a weigh-in can be logged.
const int kWeightBackfillDays = 365;

const _sheetBg = Color(0xFF1a1726);
const _fieldBg = Color(0xFF0f0d12);
const _border = Color(0xFF2a2733);
const _text = Color(0xFFe8e0f5);
const _muted = Color(0xFF7a6e90);

/// Bottom sheet to log a weigh-in for today or an earlier day. Returns
/// true if something was saved.
Future<bool> showLogWeightSheet(
  BuildContext context, {
  required Color accent,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _sheetBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _LogWeightSheet(accent: accent),
  );
  return saved == true;
}

class _LogWeightSheet extends StatefulWidget {
  final Color accent;
  const _LogWeightSheet({required this.accent});

  @override
  State<_LogWeightSheet> createState() => _LogWeightSheetState();
}

class _LogWeightSheetState extends State<_LogWeightSheet> {
  late final DateTime _today;
  late DateTime _date;
  final _ctrl = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final t = DailyTrackingService.trackingDate;
    _today = DateTime(t.year, t.month, t.day);
    _date = _today;
    _prefill();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// That day's entry if there is one, otherwise the latest weigh-in.
  void _prefill() {
    final existing = WeightLogService.entryOn(_date);
    final latest = WeightLogService.history();
    final value = existing ?? (latest.isEmpty ? null : latest.last.weight);
    _ctrl.text = value?.toStringAsFixed(1) ?? '';
  }

  void _setDate(DateTime d) {
    setState(() {
      _date = DateTime(d.year, d.month, d.day);
      _error = null;
      _prefill();
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _today.subtract(const Duration(days: kWeightBackfillDays)),
      lastDate: _today,
      helpText: 'Weigh-in date',
    );
    if (picked != null) _setDate(picked);
  }

  Future<void> _save() async {
    final unit = WeightLogService.unit;
    final v = double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));
    final (lo, hi) = unit == 'lbs' ? (45.0, 880.0) : (20.0, 400.0);
    if (v == null || v < lo || v > hi) {
      setState(
        () => _error =
            'Enter a weight between ${lo.round()} and '
            '${hi.round()} $unit.',
      );
      return;
    }
    setState(() => _saving = true);
    await WeightLogService.log(v, _date);
    if (mounted) Navigator.of(context).pop(true);
  }

  static String _fmt(DateTime d) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${m[d.month - 1]} ${d.day}, ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    final unit = WeightLogService.unit;
    final yesterday = _today.subtract(const Duration(days: 1));
    final isToday = _date == _today;
    final isYesterday = _date == yesterday;
    final existing = WeightLogService.entryOn(_date);

    Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: _fieldBg,
      selectedColor: accent.withValues(alpha: 0.18),
      side: BorderSide(
        color: selected ? accent.withValues(alpha: 0.7) : _border,
      ),
      labelStyle: TextStyle(
        color: selected ? accent : _muted,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Log your weight',
                style: TextStyle(
                  color: _text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'For today, or a day you forgot to log.',
                style: TextStyle(color: _muted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  chip('Today', isToday, () => _setDate(_today)),
                  chip('Yesterday', isYesterday, () => _setDate(yesterday)),
                  chip(
                    isToday || isYesterday ? 'Earlier day…' : _fmt(_date),
                    !isToday && !isYesterday,
                    _pickDate,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                style: const TextStyle(color: _text, fontSize: 18),
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  labelText: 'Weight on ${_fmt(_date)}',
                  labelStyle: const TextStyle(color: _muted),
                  suffixText: unit,
                  suffixStyle: const TextStyle(color: _muted),
                  errorText: _error,
                  filled: true,
                  fillColor: _fieldBg,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: _border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: accent),
                  ),
                ),
              ),
              if (existing != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Replaces the ${existing.toStringAsFixed(1)} $unit '
                  'logged that day.',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: const Color(0xFF111015),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _saving ? 'Saving…' : 'Save',
                    style: const TextStyle(fontWeight: FontWeight.w700),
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
