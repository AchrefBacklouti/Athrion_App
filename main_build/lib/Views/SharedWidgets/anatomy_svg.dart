import 'package:flutter/services.dart';
import 'package:main_build/Models/muscle_group.dart';
import 'package:xml/xml.dart';

/// Shared by the Fitness Overview body map and the exercise muscle maps.
/// Loads one of the anatomy SVGs and paints each muscle group.

String _colorToHex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

// ─────────────────────────────────────────────
// SVG colour injection
// ─────────────────────────────────────────────
Future<String> buildColoredAnatomySvg(
  String assetPath,
  Map<MuscleGroup, Color> muscleColors, {
  required Color bgColor,
  required Color outlineColor,
}) async {
  String svg = await rootBundle.loadString(assetPath);

  final bgHex = _colorToHex(bgColor);
  final outlineHex = _colorToHex(outlineColor);

  // Step 1 — blank every white/black stroke & fill → background colour
  // Handles both SVG attribute form (stroke="white") and CSS style form (stroke:white)
  svg = svg
      .replaceAll('stroke="white"', 'stroke="$bgHex"')
      .replaceAll('stroke="#FFFFFF"', 'stroke="$bgHex"')
      .replaceAll('stroke="#ffffff"', 'stroke="$bgHex"')
      .replaceAll('stroke="#000000"', 'stroke="$bgHex"')
      .replaceAll('stroke="black"', 'stroke="$bgHex"')
      .replaceAll('stroke="#000"', 'stroke="$bgHex"')
      .replaceAll('fill="white"', 'fill="$bgHex"')
      .replaceAll('fill="#FFFFFF"', 'fill="$bgHex"')
      .replaceAll('fill="#ffffff"', 'fill="$bgHex"')
      .replaceAll('fill="#D9D9D9"', 'fill="$bgHex"')
      // CSS style="" variants
      .replaceAll('stroke:white', 'stroke:$bgHex')
      .replaceAll('stroke:#FFFFFF', 'stroke:$bgHex')
      .replaceAll('stroke:#ffffff', 'stroke:$bgHex')
      .replaceAll('stroke:#000000', 'stroke:$bgHex')
      .replaceAll('stroke:black', 'stroke:$bgHex')
      .replaceAll('stroke:#000', 'stroke:$bgHex')
      .replaceAll('fill:white', 'fill:$bgHex')
      .replaceAll('fill:#FFFFFF', 'fill:$bgHex')
      .replaceAll('fill:#ffffff', 'fill:$bgHex')
      .replaceAll('fill:#D9D9D9', 'fill:$bgHex');

  // Step 2 — restore humanoid silhouette strokes → outlineColour (textPrimary)
  // face.svg uses id="front_outline"; back.svg uses id="back_ouline" (SVG typo)
  // Handles <path>, self-closing <g>, and <g>…</g> with stroke as attribute OR in style=""
  String applyOutline(String s) => s
      .replaceAll(
        RegExp(r'\bstroke="[^"]*"', caseSensitive: false),
        'stroke="$outlineHex"',
      )
      .replaceAllMapped(
        RegExp(r'\bstroke:([^;}" ]+)', caseSensitive: false),
        (_) => 'stroke:$outlineHex',
      );

  for (final outlineId in ['front_outline', 'back_ouline']) {
    final eid = RegExp.escape(outlineId);

    // Self-closing <path id="outlineId" … />
    svg = svg.replaceAllMapped(
      RegExp(
        r'(<path\b)([^>]*\bid="' + eid + r'"[^>]*?)(/>)',
        caseSensitive: false,
      ),
      (m) => '${m[1]}${applyOutline(m[2]!)}${m[3]}',
    );

    // Non-self-closing <path id="outlineId" …> … </path>
    svg = svg.replaceAllMapped(
      RegExp(
        r'(<path\b)([^>]*\bid="' + eid + r'"[^>]*?)>(.*?)(</path>)',
        caseSensitive: false,
        dotAll: true,
      ),
      (m) => '${m[1]}${applyOutline(m[2]!)}>${m[3]}${m[4]}',
    );

    // <g id="outlineId" …> … </g> — fix opening tag attrs + all child strokes
    svg = svg.replaceAllMapped(
      RegExp(
        r'(<g\b)([^>]*\bid="' + eid + r'"[^>]*)(>)(.*?)(</g>)',
        caseSensitive: false,
        dotAll: true,
      ),
      (m) =>
          '${m[1]}${applyOutline(m[2]!)}${m[3]}${applyOutline(m[4]!)}${m[5]}',
    );
  }

  // Step 3 — per-muscle fill. Parsed as XML because muscle groups nest
  // (e.g. abs > abs_up), which a regex can't match reliably. Strokes stay
  // background-coloured so adjacent muscles keep a visible gap.
  final doc = XmlDocument.parse(svg);
  final byId = <String, XmlElement>{
    for (final el in doc.descendantElements)
      if (el.getAttribute('id') case final id?) id: el,
  };
  for (final entry in muscleColors.entries) {
    final hex = _colorToHex(entry.value);
    for (final id in entry.key.svgIds) {
      final root = byId[id];
      if (root == null) continue;
      for (final el in [root, ...root.descendantElements]) {
        final fill = el.getAttribute('fill');
        if (fill != null && fill != 'none') el.setAttribute('fill', hex);
      }
    }
  }

  return doc.toXmlString();
}
