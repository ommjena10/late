import 'package:material_ui/material_ui.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/hostel_hero_card.dart';
import 'new_request_screen.dart';

const _roomOptions = ['Single', 'Double', 'Triple'];

/// Product-detail style screen: a picture, a white sheet with the price, room options,
/// description and amenities, and a navy action button at the bottom. Fits one screen:
/// in landscape the picture sits on the left, and the sheet shrinks to fit.
class HostelDetailScreen extends StatefulWidget {
  const HostelDetailScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<HostelDetailScreen> createState() => _HostelDetailScreenState();
}

class _HostelDetailScreenState extends State<HostelDetailScreen> {
  bool _saved = false;
  String _room = 'Double';

  void _showFullDescription(Hostel hostel) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(hostel.name),
        content: SingleChildScrollView(
          child: Text(
            hostel.description,
            style: const TextStyle(
              fontSize: 14,
              height: 1.6,
              color: AppColors.inkMuted,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  /// The top row: back and favourite.
  Widget _topRow() {
    return Row(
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
    );
  }

  /// The white sheet: name, price, room type, description and amenities.
  Widget _sheet(Hostel hostel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hostel.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${hostel.block} · North Campus',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.inkMuted,
                    ),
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
        const SizedBox(height: 14),
        const Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '₹4,500',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
            SizedBox(width: 6),
            Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Text(
                '/ month',
                style: TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const Text(
          'Room type',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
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
        const SizedBox(height: 18),
        const Text(
          'Description',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          hostel.description,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            height: 1.6,
            color: AppColors.inkMuted,
          ),
        ),
        GestureDetector(
          onTap: () => _showFullDescription(hostel),
          child: const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Read more',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Amenities',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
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
    );
  }

  /// The sheet's content, shrunk to fit the space it is given.
  Widget _fittedSheet(Hostel hostel) {
    return LayoutBuilder(
      builder: (context, box) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(width: box.maxWidth, child: _sheet(hostel)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hostel = appStore.hostel;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height;

    final Widget body;
    if (wide) {
      body = SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    _topRow(),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: const PlaceholderHero(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 5,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: AppShadows.card,
                  ),
                  child: _fittedSheet(hostel),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      body = Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 190,
            child: PlaceholderHero(),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: _topRow(),
            ),
          ),
          Positioned(
            top: 160,
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              ),
              child: _fittedSheet(hostel),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      body: body,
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
