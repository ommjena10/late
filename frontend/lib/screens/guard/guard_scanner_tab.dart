import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/mock_store.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/fit_page.dart';
import '../notifications_screen.dart';

/// Gate scanner: point the camera at a student barcode to allow entry or exit.
/// Every scan is recorded with the guard's name, date and time.
///
/// The camera takes whatever height the rest of the screen leaves, so nothing scrolls.
/// In landscape the camera sits beside the result and the controls.
class GuardScannerTab extends StatefulWidget {
  const GuardScannerTab({super.key, required this.user});

  final AppUser user;

  @override
  State<GuardScannerTab> createState() => _GuardScannerTabState();
}

class _GuardScannerTabState extends State<GuardScannerTab> {
  final MobileScannerController _camera = MobileScannerController();
  bool _entering = true;
  bool _busy = false;
  bool _unknown = false;
  GateScan? _last;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  Future<void> _handleCode(String code) async {
    if (_busy) return;
    _busy = true;
    final res = await appStore.scanBarcodeAsync(
      code,
      entering: _entering,
      guard: widget.user.name,
    );
    if (!mounted) return;
    setState(() {
      _last = res.scan;
      _unknown = res.scan == null;
    });
    // A short cooldown so one barcode is not read twice by accident.
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) _busy = false;
    });
  }

  void _onDetect(BarcodeCapture capture) {
    if (capture.barcodes.isEmpty) return;
    final code = capture.barcodes.first.rawValue;
    if (code != null) _handleCode(code);
  }

  Future<void> _simulate() async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await appStore.simulateScanAsync(
      entering: _entering,
      guard: widget.user.name,
    );
    if (!mounted) return;
    setState(() {
      _last = res.scan;
      _unknown = false;
      _busy = false;
    });
    if (res.error != null) {
      showAppMessage(context, res.error!);
    }
  }

  Widget _camerView() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _camera, onDetect: _onDetect),
          Center(
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.accent, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _ResultCard(scan: _last, unknown: _unknown),
        const SizedBox(height: 12),
        SecondaryButton(
          label: 'Simulate scan (demo)',
          icon: Icons.bolt,
          onPressed: _simulate,
        ),
        const SizedBox(height: 10),
        const Text(
          'Entries after curfew need an approved late entry. Repeat scans within 2 minutes '
          'are ignored. If a barcode will not read, use the Search tab to record entry or '
          'exit by hand.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: AppColors.inkMuted,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        final wide = size.width > size.height;

        return FitPage(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Gate scanner',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${widget.user.name} · ${widget.user.hostel}',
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
                NotificationBell(
                  count: appStore.unreadCountFor(widget.user),
                  onTap: () =>
                      openPage(context, NotificationsScreen(user: widget.user)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SegmentPicker<bool>(
              options: const [
                SegmentOption(true, 'Entry'),
                SegmentOption(false, 'Exit'),
              ],
              selected: _entering,
              onChanged: (v) => setState(() => _entering = v),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: wide
                  ? Row(
                      children: [
                        Expanded(flex: 5, child: _camerView()),
                        const SizedBox(width: 14),
                        Expanded(
                          flex: 4,
                          child: LayoutBuilder(
                            builder: (context, box) => FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.topCenter,
                              child: SizedBox(
                                width: box.maxWidth,
                                child: _controls(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: _camerView()),
                        const SizedBox(height: 12),
                        _controls(),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.scan, required this.unknown});

  final GateScan? scan;
  final bool unknown;

  @override
  Widget build(BuildContext context) {
    if (unknown) {
      return _card(
        background: AppColors.dangerSoft,
        icon: Icons.help_outline,
        title: 'Unknown barcode',
        subtitle: 'This code is not registered to any student.',
      );
    }
    final current = scan;
    if (current == null) {
      return const AppCard(
        child: Text(
          'Point the camera at a student barcode.',
          style: TextStyle(color: AppColors.inkMuted, fontSize: 14),
        ),
      );
    }
    final ok = current.allowed;
    final isOrange = current.statusColor == 'ORANGE';
    final bg = !ok
        ? AppColors.dangerSoft
        : (isOrange ? AppColors.accentSoft : AppColors.successSoft);
    final details = StringBuffer()
      ..write(
        '${current.student.name} · ${current.student.code} · Room ${current.student.room}',
      );
    if (current.reason != null && current.reason!.isNotEmpty) {
      details.write('\n${current.reason}');
    }
    return _card(
      background: bg,
      icon: ok
          ? (isOrange ? Icons.schedule : Icons.check_circle_outline)
          : Icons.block,
      title: ok
          ? (isOrange ? 'Late entry approved' : 'Access allowed')
          : 'Access blocked',
      subtitle: details.toString(),
    );
  }

  Widget _card({
    required Color background,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(icon, size: 28, color: AppColors.ink),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: AppColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
