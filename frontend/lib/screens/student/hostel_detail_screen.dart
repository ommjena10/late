import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/hostel_hero_card.dart';
import 'new_request_screen.dart';

const _roomOptions = ['Single', 'Double', 'Triple'];

/// Product-detail style screen: big picture, white sheet with price, room options,
/// description and amenities, and a navy action button at the bottom.
class HostelDetailScreen extends StatefulWidget {
  const HostelDetailScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<HostelDetailScreen> createState() => _HostelDetailScreenState();
}

class _HostelDetailScreenState extends State<HostelDetailScreen> {
  bool _expanded = false;
  bool _saved = false;
  String _room = 'Double';

  @override
  Widget build(BuildContext context) {
    final hostel = appStore.hostel;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 330,
            child: PlaceholderHero(),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back_ios_new,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  const Spacer(),
                  CircleIconButton(
                    icon: _saved ? Icons.favorite : Icons.favorite_border,
                    iconColor: _saved ? AppColors.accent : AppColors.ink,
                    onTap: () => setState(() => _saved = !_saved),
                  ),
                ],
              ),
            ),
          ),
          Positioned.fill(
            top: 280,
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hostel.name,
                                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${hostel.block} · North Campus',
                                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.star_rounded, size: 18, color: AppColors.accent),
                        const SizedBox(width: 4),
                        Text(
                          hostel.rating.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          '₹4,500',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            '/ month',
                            style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Room type',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final option in _roomOptions)
                          AppChoiceChip(
                            label: option,
                            selected: option == _room,
                            onTap: () => setState(() => _room = option),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Description',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      hostel.description,
                      maxLines: _expanded ? null : 3,
                      overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _expanded = !_expanded),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          _expanded ? 'See less' : 'See more',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Amenities',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final amenity in hostel.amenities)
                          InfoPill(
                            icon: amenity.icon,
                            label: amenity.label,
                            iconColor: AppColors.primary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          boxShadow: AppShadows.soft,
        ),
        child: SafeArea(
          top: false,
          child: PrimaryButton(
            label: 'Request Permission',
            icon: Icons.assignment_outlined,
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NewRequestScreen(user: widget.user),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
