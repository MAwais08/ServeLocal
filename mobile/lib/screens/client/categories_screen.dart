import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// S — All Categories with live search filtering and polished visual design.
class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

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
    final repair = _filter(MockData.repairCategories);
    final care = _filter(MockData.careCategories);
    final personal = _filter(MockData.personalCategories);
    final hasResults = repair.isNotEmpty || care.isNotEmpty || personal.isNotEmpty;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'All Categories',
              subtitle: _query.isNotEmpty ? 'Filtered by "${_searchCtrl.text}"' : null,
              bottom: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                  style: SL.manrope(13.5, color: Colors.white),
                  cursorColor: Colors.white,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    icon: Icon(Icons.search_rounded,
                        size: 18, color: Colors.white.withValues(alpha: .85)),
                    hintText: 'Search categories…',
                    hintStyle: SL.manrope(13.5, color: Colors.white.withValues(alpha: .7)),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),
            ),
            Expanded(
              child: !hasResults
                  ? SLEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No categories found',
                      subtitle: 'Try searching for something else like "Plumbing", "Cleaning", or "Moving".',
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(22, 20, 22, 34),
                      children: [
                        if (repair.isNotEmpty) ...[
                          const SLSectionLabel('Home Repair'),
                          const SizedBox(height: 10),
                          _group(context, repair),
                          const SizedBox(height: 18),
                        ],
                        if (care.isNotEmpty) ...[
                          const SLSectionLabel('Home Care'),
                          const SizedBox(height: 10),
                          _group(context, care),
                          const SizedBox(height: 18),
                        ],
                        if (personal.isNotEmpty) ...[
                          const SLSectionLabel('Personal & Auto'),
                          const SizedBox(height: 10),
                          _group(context, personal),
                          const SizedBox(height: 18),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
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
                      child: Text(cats[i].label,
                          style: SL.manrope(14, weight: FontWeight.w700)),
                    ),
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
