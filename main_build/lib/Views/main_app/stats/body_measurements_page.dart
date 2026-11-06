import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/data/body_measurement_service.dart';

/// Readings per site; the saved value is their average.
const int kReadingsPerSite = 3;

/// Input page for one measuring session. Pops `true` after saving.
class BodyMeasurementsPage extends StatefulWidget {
  const BodyMeasurementsPage({super.key});

  @override
  State<BodyMeasurementsPage> createState() => _BodyMeasurementsPageState();
}

class _BodyMeasurementsPageState extends State<BodyMeasurementsPage> {
  late final Map<MeasureSite, List<TextEditingController>> _fields = {
    for (final s in MeasureSite.values)
      s: List.generate(kReadingsPerSite, (_) => TextEditingController()),
  };
  final _bodyFat = TextEditingController();
  bool _saving = false;

  static const _sections = <(String, List<MeasureSite>)>[
    (
      'Torso',
      [
        MeasureSite.chest,
        MeasureSite.shoulders,
        MeasureSite.waist,
        MeasureSite.hips,
      ],
    ),
    (
      'Arms',
      [
        MeasureSite.armLeft,
        MeasureSite.armRight,
        MeasureSite.forearmLeft,
        MeasureSite.forearmRight,
      ],
    ),
    (
      'Legs',
      [
        MeasureSite.thighLeft,
        MeasureSite.thighRight,
        MeasureSite.calfLeft,
        MeasureSite.calfRight,
      ],
    ),
    ('Frame', [MeasureSite.wrist, MeasureSite.ankle]),
  ];

  @override
  void dispose() {
    for (final list in _fields.values) {
      for (final c in list) {
        c.dispose();
      }
    }
    _bodyFat.dispose();
    super.dispose();
  }

  static double? _parse(String s) {
    final v = double.tryParse(s.trim().replaceAll(',', '.'));
    return v == null || v <= 0 ? null : v;
  }

  Map<MeasureSite, List<double>> get _readings => {
    for (final e in _fields.entries)
      if ([for (final c in e.value) ?_parse(c.text)] case final r
          when r.isNotEmpty)
        e.key: r,
  };

  Future<void> _save() async {
    final readings = _readings;
    if (readings.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter at least one measurement.')),
      );
      return;
    }
    setState(() => _saving = true);
    await BodyMeasurementService.save(
      readings: readings,
      bodyFatPercent: _parse(_bodyFat.text),
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    InputDecoration deco(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: c.textMuted, fontSize: 13),
      isDense: true,
      filled: true,
      fillColor: c.inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide(color: c.border),
      ),
    );

    Widget numberField(TextEditingController ctrl, String hint) => TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      style: TextStyle(color: c.textPrimary, fontSize: 14),
      textAlign: TextAlign.center,
      decoration: deco(hint),
    );

    Widget site(MeasureSite s) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${s.label} (cm)',
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(s.hint, style: TextStyle(color: c.textMuted, fontSize: 12)),
          const SizedBox(height: 6),
          Row(
            children: [
              for (var i = 0; i < kReadingsPerSite; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: numberField(_fields[s]![i], '#${i + 1}')),
              ],
            ],
          ),
        ],
      ),
    );

    Widget card(List<Widget> children) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );

    TextStyle heading() => TextStyle(
      color: c.textPrimary,
      fontSize: 16,
      fontWeight: FontWeight.bold,
    );

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        backgroundColor: c.background,
        foregroundColor: c.textPrimary,
        elevation: 0,
        title: const Text('Body measurements'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            card([
              Text('How to measure', style: heading()),
              const SizedBox(height: 6),
              for (final step in kMeasurementProtocol)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '•  $step',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                'Skip any site you don\'t want to track.',
                style: TextStyle(color: c.textMuted, fontSize: 12),
              ),
            ]),
            for (final (title, sites) in _sections)
              card([
                Text(title, style: heading()),
                for (final s in sites) site(s),
              ]),
            card([
              Text('Body fat (optional)', style: heading()),
              const SizedBox(height: 2),
              Text(
                'From a smart scale, calipers or a DEXA scan. Helps tell '
                'muscle gain from fat gain.',
                style: TextStyle(color: c.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 8),
              SizedBox(width: 120, child: numberField(_bodyFat, '%')),
            ]),
            const SizedBox(height: 4),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.background,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _saving ? 'Saving…' : 'Save measurements',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
