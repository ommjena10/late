import 'package:material_ui/material_ui.dart';

import 'common.dart';

/// A page that fills the screen once, without scrolling.
///
/// In portrait the children stack in one column, and the one [Expanded] child (usually a
/// PagedList) takes the leftover height.
///
/// In landscape the list moves to the right, with its heading (the nearest SectionTitle
/// above it) and everything else goes on the left. The left side is shrunk to fit the
/// height if it has to, so nothing scrolls.
class FitPage extends StatelessWidget {
  const FitPage({
    super.key,
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 16),
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final listIndex = children.indexWhere((child) => child is Expanded);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: padding,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth > box.maxHeight;
            if (!wide || listIndex < 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              );
            }

            // The heading of the list, if there is one just above it, moves with the list.
            var rightStart = listIndex;
            for (var i = listIndex - 1; i >= 0; i--) {
              if (children[i] is SectionTitle) {
                rightStart = i;
                break;
              }
            }
            final list = (children[listIndex] as Expanded).child;
            final leftWidth = (box.maxWidth - 16) * 0.42;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: leftWidth,
                  child: shrinkToFit([
                    ...children.sublist(0, rightStart),
                    ...children.sublist(listIndex + 1),
                  ], leftWidth),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...children.sublist(rightStart, listIndex),
                      Expanded(child: list),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A page with fixed content, such as a profile or a form. It does not scroll while
/// everything fits. If it does not fit (for example while the keyboard is open), it
/// scrolls rather than cutting content off. Do not put Expanded children in it.
///
/// In landscape the content is split in two: the first [leftCount] children on the left and
/// the rest on the right. Without [leftCount], the whole page shrinks to fit the height.
class FitScrollPage extends StatelessWidget {
  const FitScrollPage({
    super.key,
    required this.children,
    this.leftCount,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 16),
  });

  final List<Widget> children;
  final int? leftCount;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: padding,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth > box.maxHeight;
            final split = leftCount;
            if (!wide) {
              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              );
            }

            if (split == null) {
              // Landscape without a split: the whole page shrinks to fit the height.
              return shrinkToFit(children, box.maxWidth);
            }

            final half = (box.maxWidth - 16) / 2;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: half,
                  child: shrinkToFit(children.take(split).toList(), half),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: half,
                  child: shrinkToFit(children.skip(split).toList(), half),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Stacks [children] at [width] and scales the stack down, if it is too tall for the
/// height it is given, so that it fits without scrolling.
Widget shrinkToFit(List<Widget> children, double width) {
  return FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}
