import 'dart:io';

import 'package:flutter/material.dart';
import 'package:main_build/Theme/app_theme.dart';
import 'package:main_build/data/workout_plans.dart';

/// A plan's cover image: the user's photo or the plan's bundled image,
/// otherwise (or if the image can't be loaded) a drawn cover, so a plan
/// without a picture never shows a broken image.
class PlanCover extends StatelessWidget {
  const PlanCover({
    super.key,
    required this.plan,
    this.photoFirst = false,
    this.radius = 16,
  });

  final WorkoutPlan plan;

  /// Prefer the user's own photo over the bundled image (custom plans).
  final bool photoFirst;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final path = plan.imagePath;
    final photo = path != null && File(path).existsSync() ? File(path) : null;
    final asset = plan.imageAsset;

    Widget fallback(BuildContext context, Object _, StackTrace? _) =>
        const PlanCoverPlaceholder();

    final Widget image;
    if (photo != null && (photoFirst || asset == null)) {
      image = Image.file(photo, fit: BoxFit.cover, errorBuilder: fallback);
    } else if (asset != null) {
      image = Image.asset(asset, fit: BoxFit.cover, errorBuilder: fallback);
    } else {
      image = const PlanCoverPlaceholder();
    }
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: image);
  }
}

/// Drawn cover for plans without a picture.
class PlanCoverPlaceholder extends StatelessWidget {
  const PlanCoverPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.accent.withValues(alpha: 0.35), c.surfaceRaised],
            ),
          ),
          child: Center(
            child: Icon(
              Icons.fitness_center_rounded,
              size: side.isFinite ? side * 0.32 : 32,
              color: c.accent.withValues(alpha: 0.75),
            ),
          ),
        );
      },
    );
  }
}
