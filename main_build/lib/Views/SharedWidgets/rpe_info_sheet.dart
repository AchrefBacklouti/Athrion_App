import 'package:flutter/material.dart';
import 'package:main_build/Theme/app_theme.dart';

/// RPE scale used across the app: what each value feels like.
const List<(String, String, String)> kRpeScale = [
  ('10', '0 reps left', 'Couldn\'t do another rep.'),
  ('9', '1 rep left', 'One more, barely.'),
  ('8', '2 reps left', 'The bar slows down; two more with good form.'),
  ('7', '3 reps left', 'Hard, but clearly a few more in the tank.'),
  ('≤ 6', '4+ reps left', 'Warm-up or technique work.'),
];

/// Bottom sheet explaining RPE, so set ratings stay consistent.
Future<void> showRpeInfo(BuildContext context) {
  final c = context.colors;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: c.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What is RPE?',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Rate of Perceived Exertion: how hard a set was, judged by how '
              'many more reps you could have done with good form.',
              style: TextStyle(color: c.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 14),
            for (final (rpe, left, feel) in kRpeScale)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(
                        rpe,
                        style: TextStyle(
                          color: c.accent,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '$left  ',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: feel,
                              style: TextStyle(color: c.textSecondary),
                            ),
                          ],
                        ),
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            Text(
              'Tips',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            for (final tip in const [
              'Most people think they\'re closer to failure than they are. '
                  'If unsure, pick the lower number.',
              'Rate the set right after finishing it, not at the end of the '
                  'workout.',
              'Leave it as "–" rather than guessing. Unrated sets are still '
                  'counted, just with less confidence.',
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Text(
                  '•  $tip',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
