import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../routes.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// S — All Categories.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'All Categories',
              bottom: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded,
                        size: 17, color: Colors.white.withValues(alpha: .8)),
                    const SizedBox(width: 10),
                    Text('Search categories…',
                        style: SL.manrope(13.5, color: Colors.white.withValues(alpha: .8))),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  const SLSectionLabel('Home Repair'),
                  const SizedBox(height: 10),
                  _group(context, MockData.repairCategories),
                  const SizedBox(height: 18),
                  const SLSectionLabel('Home Care'),
                  const SizedBox(height: 10),
                  _group(context, MockData.careCategories),
                  const SizedBox(height: 18),
                  const SLSectionLabel('Personal & Auto'),
                  const SizedBox(height: 10),
                  _group(context, MockData.personalCategories),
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
              onTap: () => Navigator.pushNamed(context, Routes.explore),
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
                        child:
                            Text(cats[i].label, style: SL.manrope(14, weight: FontWeight.w700))),
                    Text('${cats[i].pros} pros', style: SL.manrope(12, color: SL.hint)),
                    const SizedBox(width: 6),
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
