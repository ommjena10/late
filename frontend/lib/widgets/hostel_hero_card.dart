import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Stand-in for a photo. Replace with Image.network or an asset when real photos exist.
class PlaceholderHero extends StatelessWidget {
  const PlaceholderHero({super.key, this.icon = Icons.apartment_rounded});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF3F4F7), Color(0xFFE4E7EE)],
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 72,
          color: AppColors.primary.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

/// Product-style card: picture on top, name and location below, rating on the right.
class HostelHeroCard extends StatelessWidget {
  const HostelHeroCard({
    super.key,
    required this.hostel,
    this.onTap,
    this.trailing,
    this.imageHeight = 170,
  });

  final Hostel hostel;
  final VoidCallback? onTap;
  final Widget? trailing;
  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: imageHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const PlaceholderHero(),
                    if (trailing != null)
                      Positioned(top: 10, right: 10, child: trailing!),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hostel.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 15,
                              color: AppColors.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '${hostel.block} · North Campus',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  InfoPill(
                    icon: Icons.star_rounded,
                    label: hostel.rating.toStringAsFixed(1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
