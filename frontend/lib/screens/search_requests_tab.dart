import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import '../widgets/request_card.dart';

/// Search across requests. `include` limits which requests this user can see.
class SearchRequestsTab extends StatefulWidget {
  const SearchRequestsTab({
    super.key,
    required this.include,
    this.showStudent = false,
  });

  final bool Function(LeaveRequest request) include;
  final bool showStudent;

  @override
  State<SearchRequestsTab> createState() => _SearchRequestsTabState();
}

class _SearchRequestsTabState extends State<SearchRequestsTab> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _matches(LeaveRequest r, String q) {
    if (q.isEmpty) return true;
    return r.student.name.toLowerCase().contains(q) ||
        r.student.code.toLowerCase().contains(q) ||
        r.type.label.toLowerCase().contains(q) ||
        r.status.label.toLowerCase().contains(q) ||
        r.reason.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: appStore,
      builder: (context, child) {
        final q = _query.trim().toLowerCase();
        final results = appStore.requests
            .where((r) => widget.include(r) && _matches(r, q))
            .toList();

        return SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const Text(
                'Search',
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, height: 1.1),
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: _controller,
                hint: 'Name, roll no, type or status',
                icon: Icons.search,
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 20),
              if (results.isEmpty)
                const EmptyState(icon: Icons.search_off, message: 'No matching requests.')
              else
                ...results.expand(
                  (r) => [
                    RequestCard(request: r, showStudent: widget.showStudent),
                    const SizedBox(height: 12),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
