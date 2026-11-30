import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final state = ref.watch(itemsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(strings.statsTitle)),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text(strings.errorGeneric)),
        data: (items) {
          final counts = ClothingCategory.values
              .map(
                (category) =>
                    items.where((item) => item.category == category).length,
              )
              .toList();
          final worn = items.where((item) => item.timesWorn > 0).toList()
            ..sort((a, b) => b.timesWorn.compareTo(a.timesWorn));
          final leastWorn = [...items]
            ..sort((a, b) => a.timesWorn.compareTo(b.timesWorn));
          final costEntries = items
              .where((item) => item.price != null && item.timesWorn > 0)
              .toList();
          final costPerWear = costEntries.isEmpty
              ? 0.0
              : costEntries.fold<double>(
                      0,
                      (total, item) => total + item.price! / item.timesWorn,
                    ) /
                    costEntries.length;
          final colors = <String, int>{};
          for (final item in items) {
            colors.update(item.color, (count) => count + 1, ifAbsent: () => 1);
          }
          final frequency = List.generate(7, (index) {
            final date = DateTime.now().subtract(Duration(days: 6 - index));
            return items
                .where(
                  (item) =>
                      item.lastWornAt != null &&
                      item.lastWornAt!.year == date.year &&
                      item.lastWornAt!.month == date.month &&
                      item.lastWornAt!.day == date.day,
                )
                .length
                .toDouble();
          });
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: strings.totalItems,
                      value: '${items.length}',
                      icon: Icons.checkroom_rounded,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _MetricCard(
                      label: strings.itemsInLaundry,
                      value: '${items.where((item) => item.inLaundry).length}',
                      icon: Icons.local_laundry_service_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.filterColor,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (colors.isEmpty)
                        Text(strings.noItems)
                      else
                        Wrap(
                          alignment: WrapAlignment.spaceAround,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SizedBox(
                              height: 128,
                              width: 128,
                              child: PieChart(
                                PieChartData(
                                  centerSpaceRadius: 28,
                                  sections: [
                                    for (final entry in colors.entries.toList())
                                      PieChartSectionData(
                                        value: entry.value.toDouble(),
                                        color:
                                            AppColors.chartColors[colors.keys
                                                    .toList()
                                                    .indexOf(entry.key) %
                                                AppColors.chartColors.length],
                                        showTitle: false,
                                        radius: 24,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            ...colors.entries
                                .take(5)
                                .map(
                                  (entry) => Padding(
                                    padding: const EdgeInsets.all(
                                      AppSpacing.xs,
                                    ),
                                    child: Chip(
                                      avatar: CircleAvatar(
                                        backgroundColor:
                                            AppColors.chartColors[colors.keys
                                                    .toList()
                                                    .indexOf(entry.key) %
                                                AppColors.chartColors.length],
                                      ),
                                      label: Text(
                                        '${colorLabel(strings, entry.key)} · ${entry.value}',
                                      ),
                                    ),
                                  ),
                                ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.categoryBreakdown,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        height: 200,
                        child: BarChart(
                          BarChartData(
                            alignment: BarChartAlignment.spaceAround,
                            maxY:
                                (counts.fold<int>(
                                          0,
                                          (max, value) =>
                                              value > max ? value : max,
                                        ) +
                                        1)
                                    .toDouble(),
                            gridData: const FlGridData(show: false),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              leftTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (value, meta) {
                                    final index = value.toInt();
                                    if (index < 0 ||
                                        index >=
                                            ClothingCategory.values.length) {
                                      return const SizedBox.shrink();
                                    }
                                    final category =
                                        ClothingCategory.values[index];
                                    final label = categoryLabel(
                                      strings,
                                      category,
                                    );
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        label.length > 5
                                            ? label.substring(0, 4)
                                            : label,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            barGroups: List.generate(
                              counts.length,
                              (index) => BarChartGroupData(
                                x: index,
                                barRods: [
                                  BarChartRodData(
                                    toY: counts[index].toDouble(),
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    width: 18,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.statsInsight,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SizedBox(
                        height: 150,
                        child: LineChart(
                          LineChartData(
                            gridData: const FlGridData(show: false),
                            titlesData: const FlTitlesData(
                              topTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            lineBarsData: [
                              LineChartBarData(
                                spots: [
                                  for (
                                    var index = 0;
                                    index < frequency.length;
                                    index++
                                  )
                                    FlSpot(index.toDouble(), frequency[index]),
                                ],
                                isCurved: true,
                                color: Theme.of(context).colorScheme.primary,
                                barWidth: 3,
                                dotData: const FlDotData(show: false),
                                belowBarData: BarAreaData(
                                  show: true,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.wornMost,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      for (final item in worn.take(3))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: Color(item.colorValue),
                          ),
                          title: Text(itemNameLabel(strings, item.name)),
                          trailing: Text('${item.timesWorn}×'),
                        ),
                      Text(
                        '${strings.costPerWear}: ${costPerWear.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const Divider(),
                      Text(
                        strings.leastWorn,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      for (final item in leastWorn.take(3))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: Color(item.colorValue),
                          ),
                          title: Text(itemNameLabel(strings, item.name)),
                          trailing: Text('${item.timesWorn}×'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: AppSpacing.sm),
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          Text(
            label,
            maxLines: 2,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}
