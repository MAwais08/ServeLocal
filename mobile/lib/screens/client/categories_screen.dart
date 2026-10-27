import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// S — All Categories. Sections + counts come from `GET /api/categories` via
/// [CatalogController]; groups are rendered in server order, not hardcoded.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CatalogController>().loadCategories();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ServiceCategory> _filter(List<ServiceCategory> list) {
    if (_query.isEmpty) return list;
    return list.where((c) => c.label.toLowerCase().contains(_query)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<CatalogController>();
    final filteredGroups = [
      for (final g in catalog.categoryGroups)
        CategoryGroup(g.name, _filter(g.categories)),
    ].where((g) => g.categories.isNotEmpty).toList();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'All Categories',
              subtitle: _query.isNotEmpty ? 'Filtered by "${_searchCtrl.text}"' : null,
              bottom: SLTextField(
                controller: _searchCtrl,
                icon: Icons.search_rounded,
                hint: 'Search categories…',
                fill: Colors.white.withValues(alpha: .16),
                onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                suffix: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 16),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
            Expanded(child: _body(catalog, filteredGroups)),
          ],
        ),
      ),
    );
  }

  Widget _body(CatalogController catalog, List<CategoryGroup> filteredGroups) {
    if (catalog.isLoading && catalog.categoryGroups.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: SL.teal));
    }
    if (catalog.errorMessage != null && catalog.categoryGroups.isEmpty) {
      return SLEmptyState(
        icon: Icons.cloud_off_rounded,
        title: "Couldn't load categories",
        subtitle: catalog.errorMessage,
      );
    }
    if (filteredGroups.isEmpty) {
      return SLEmptyState(
        icon: Icons.search_off_rounded,
        title: _query.isEmpty ? 'No categories yet' : 'No categories found',
        subtitle: _query.isEmpty
            ? 'Check back soon — new categories will show up here.'
            : 'Try searching for something else like "Plumbing", "Cleaning", or "Moving".',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 34),
      children: [
        for (final g in filteredGroups) ...[
          SLSectionLabel(g.name),
          const SizedBox(height: 10),
          _group(context, g.categories),
          const SizedBox(height: 18),
        ],
      ],
    );
  }

  Widget _group(BuildContext context, List<ServiceCategory> cats) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: SL.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < cats.length; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pushNamed(context, Routes.explore,
                  arguments: {'category': cats[i].label}),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                decoration: BoxDecoration(
                  border: i == cats.length - 1
                      ? null
                      : const Border(bottom: BorderSide(color: SL.divider)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: SL.teal.withValues(alpha: .09),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(cats[i].icon, size: 19, color: SL.teal),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Text(
                        cats[i].label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SL.manrope(14, weight: FontWeight.w700),
                      ),
                    ),
                    if (cats[i].pros > 0) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: SL.tealSoft,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text('${cats[i].pros} pros',
                            style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.teal)),
                      ),
                      const SizedBox(width: 8),
                    ],
                    const Icon(Icons.chevron_right_rounded, size: 18, color: SL.faint),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
