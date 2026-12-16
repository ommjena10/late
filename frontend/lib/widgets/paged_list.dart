import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'common.dart';

/// A list that fits the height it is given, so nothing needs to scroll.
///
/// It shows as many rows as fit, one page at a time, with previous and next buttons for
/// the rest. Put it in an [Expanded] at the bottom of a column. Rows are [rowHeight] tall
/// unless [heightOf] gives a height for a particular item.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.rowHeight = 80,
    this.heightOf,
    this.gap = 10,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyMessage = 'Nothing here yet.',
  });

  final List<T> items;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final double rowHeight;
  final double Function(T item)? heightOf;
  final double gap;
  final IconData emptyIcon;
  final String emptyMessage;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  static const double _controlsHeight = 44;

  int _page = 0;

  @override
  void didUpdateWidget(covariant PagedList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A different list, for example after a filter changes, starts on its first page.
    if (oldWidget.items.length != widget.items.length) _page = 0;
  }

  double _heightOf(T item) => widget.heightOf?.call(item) ?? widget.rowHeight;

  /// Index of the first item on each page, for pages that are [space] pixels tall.
  /// Rows are separated by [PagedList.gap], so a page holds rows whose heights and
  /// gaps add up to no more than [space].
  List<int> _pageStarts(double space) {
    final starts = <int>[0];
    var used = 0.0;
    for (var i = 0; i < widget.items.length; i++) {
      final slot = _heightOf(widget.items[i]) + widget.gap;
      if (used > 0 && used + slot > space + widget.gap) {
        starts.add(i);
        used = 0;
      }
      used += slot;
    }
    return starts;
  }

  /// One row at its own height. A row taller than the space left (only possible on a very
  /// short screen) scrolls inside its box rather than overflowing.
  Widget _row(BuildContext context, T item, double space, double width) {
    final height = _heightOf(item);
    // A row is laid out at the list's width. If its text has grown past the row height
    // (for example with large system text), the row shrinks to fit instead of overflowing.
    final child = SizedBox(
      width: width,
      child: widget.itemBuilder(context, item),
    );
    if (height <= space) {
      return SizedBox(
        height: height,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: child,
        ),
      );
    }
    return SizedBox(
      height: math.max(0.0, space),
      child: SingleChildScrollView(
        child: SizedBox(
          height: height,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(widget.emptyIcon, size: 30, color: AppColors.inkMuted),
            const SizedBox(height: 8),
            Text(
              widget.emptyMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: AppColors.inkMuted),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final space = constraints.maxHeight - _controlsHeight;
        final starts = _pageStarts(space);
        final pageCount = starts.length;
        final page = math.min(_page, pageCount - 1);
        final start = starts[page];
        final end = page + 1 < pageCount
            ? starts[page + 1]
            : widget.items.length;
        final visible = widget.items.sublist(start, end);

        return Column(
          children: [
            Expanded(
              child: Column(
                children: [
                  for (var i = 0; i < visible.length; i++) ...[
                    if (i > 0) SizedBox(height: widget.gap),
                    _row(context, visible[i], space, constraints.maxWidth),
                  ],
                ],
              ),
            ),
            SizedBox(
              height: _controlsHeight,
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.chevron_left,
                    size: 36,
                    iconColor: page > 0 ? AppColors.ink : AppColors.border,
                    onTap: page > 0
                        ? () => setState(() => _page = page - 1)
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      pageCount == 1
                          ? '${widget.items.length} in total'
                          : 'Page ${page + 1} of $pageCount · ${widget.items.length} in total',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                  CircleIconButton(
                    icon: Icons.chevron_right,
                    size: 36,
                    iconColor: page < pageCount - 1
                        ? AppColors.ink
                        : AppColors.border,
                    onTap: page < pageCount - 1
                        ? () => setState(() => _page = page + 1)
                        : null,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
