import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/l10n/rrhh_format.dart';

import '../employees/employee_search_normalize.dart';

bool matchesListSearch(String query, Iterable<Object?> fields) {
  final terms = normalizeEmployeeSearchText(query).split(RegExp(r'\s+'));
  final content =
      normalizeEmployeeSearchText(fields.whereType<Object>().join(' '));
  return terms.every(content.contains);
}

class ListRefreshButton extends StatelessWidget {
  const ListRefreshButton(
      {required this.loading, required this.onRefresh, super.key});
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 48,
        child: IconButton.outlined(
          tooltip: 'Recargar listado',
          onPressed: loading ? null : onRefresh,
          icon: loading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.refresh),
        ),
      );
}

class SearchableListToolbar extends StatefulWidget {
  const SearchableListToolbar({
    required this.label,
    required this.onChanged,
    required this.onRefresh,
    required this.loading,
    this.count,
    this.query = '',
    super.key,
  });
  final String label;
  final ValueChanged<String> onChanged;
  final VoidCallback onRefresh;
  final bool loading;
  final int? count;
  final String query;

  @override
  State<SearchableListToolbar> createState() => _SearchableListToolbarState();
}

class _SearchableListToolbarState extends State<SearchableListToolbar> {
  late final _controller = TextEditingController(text: widget.query);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child: SizedBox(
                    height: 48,
                    child: ValueListenableBuilder(
                      valueListenable: _controller,
                      builder: (context, value, _) => TextField(
                        controller: _controller,
                        onChanged: widget.onChanged,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: widget.label,
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: value.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Limpiar búsqueda',
                                  onPressed: () {
                                    _controller.clear();
                                    widget.onChanged('');
                                  },
                                  icon: const Icon(Icons.clear),
                                ),
                        ),
                      ),
                    ))),
            const SizedBox(width: 8),
            ListRefreshButton(
                loading: widget.loading, onRefresh: widget.onRefresh),
          ]),
          if (widget.count != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                  RrhhFormat.plural(widget.count!, 'resultado', 'resultados'),
                  style: Theme.of(context).textTheme.bodySmall),
            ),
        ],
      );
}
