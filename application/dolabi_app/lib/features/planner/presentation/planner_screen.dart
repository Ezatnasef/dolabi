import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/reminder_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';

class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  CalendarFormat _format = CalendarFormat.month;

  Future<void> _assign(List<Outfit> outfits, DateTime date) async {
    final strings = AppLocalizations.of(context)!;
    if (outfits.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.noSavedLooks)));
      return;
    }
    final outfit = await showModalBottomSheet<Outfit>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: outfits
              .map(
                (value) => ListTile(
                  leading: const Icon(Icons.checkroom_rounded),
                  title: Text(value.name),
                  subtitle: Text(occasionLabel(strings, value.occasion)),
                  onTap: () => Navigator.pop(context, value),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (outfit == null) return;
    final outfitItems = await ref.read(wardrobeRepositoryProvider).getItems();
    if (!mounted) return;
    if (outfitItems
        .where((item) => outfit.itemIds.contains(item.id))
        .any((item) => item.inLaundry)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.laundryUnavailableMessage,
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    final notificationsEnabled = ref
        .read(settingsProvider)
        .notificationsEnabled;
    final reminderId = ReminderService.notificationIdForDate(
      date,
      ref.read(accountIdProvider),
    );
    var reminderScheduled = false;
    if (notificationsEnabled) {
      final permissionAccepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings.permissionTitle),
          content: Text(strings.notificationRationale),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(strings.notifications),
            ),
          ],
        ),
      );
      if (permissionAccepted == true) {
        reminderScheduled = await ReminderService().scheduleOutfitReminder(
          id: reminderId,
          outfitDate: date,
          title: strings.plannerTitle,
          body: outfitNameLabel(strings, outfit.name),
        );
      }
    }
    await ref
        .read(wardrobeRepositoryProvider)
        .savePlan(
          PlannedOutfit(
            id: 0,
            outfitId: outfit.id,
            date: date,
            notificationId: notificationsEnabled ? reminderId : null,
          ),
        );
    ref.invalidate(plansProvider);
    if (notificationsEnabled && !reminderScheduled && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(strings.reminderNotSet)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final plans = ref.watch(plansProvider);
    final outfits = ref.watch(outfitsProvider);
    final weather = ref.watch(weatherProvider);
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.planner),
        actions: [
          IconButton(
            tooltip: strings.planOutfit,
            onPressed: () async {
              if (outfits.hasValue) {
                await _assign(outfits.value!, _selectedDay);
              }
            },
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: plans.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text(strings.errorGeneric)),
        data: (scheduled) {
          final byDate = <DateTime, List<PlannedOutfit>>{};
          for (final plan in scheduled) {
            final day = DateTime(
              plan.date.year,
              plan.date.month,
              plan.date.day,
            );
            byDate.putIfAbsent(day, () => []).add(plan);
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: TableCalendar<PlannedOutfit>(
                    firstDay: DateTime.utc(2020, 1, 1),
                    lastDay: DateTime.utc(2035, 12, 31),
                    focusedDay: _focusedDay,
                    calendarFormat: _format,
                    selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                    eventLoader: (day) =>
                        byDate[DateTime(day.year, day.month, day.day)] ??
                        const [],
                    calendarBuilders: CalendarBuilders<PlannedOutfit>(
                      markerBuilder: (context, day, events) {
                        final forecast = weather.valueOrNull?.forecast
                            .where((entry) => isSameDay(entry.date, day))
                            .firstOrNull;
                        if (events.isEmpty && forecast == null) return null;
                        return Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (events.isNotEmpty)
                              Container(
                                width: AppSpacing.calendarEventDot,
                                height: AppSpacing.calendarEventDot,
                                decoration: const BoxDecoration(
                                  color: AppColors.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            if (forecast != null)
                              Icon(
                                weatherIcon(forecast.condition),
                                size: AppSpacing.calendarWeatherIcon,
                                color: AppColors.primary,
                              ),
                          ],
                        );
                      },
                    ),
                    onFormatChanged: (format) =>
                        setState(() => _format = format),
                    onPageChanged: (focusedDay) => _focusedDay = focusedDay,
                    onDaySelected: (selected, focused) => setState(() {
                      _selectedDay = selected;
                      _focusedDay = focused;
                    }),
                    calendarStyle: CalendarStyle(
                      todayDecoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: 0.3),
                        shape: BoxShape.circle,
                      ),
                      selectedDecoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                      markerDecoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AppColors.darkAccent
                            : AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              weather.when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => Text(strings.noForecast),
                data: (value) => Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cloud_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text('${strings.forecast} · ${value.city}'),
                      ),
                      Text(
                        formatTemperature(
                          value.temperature,
                          settings.temperatureUnit,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (weather.hasValue) const WeatherAttribution(),
              const SizedBox(height: AppSpacing.lg),
              SectionHeading(
                title: MaterialLocalizations.of(context)
                    .formatMediumDate(_selectedDay),
                actionLabel: strings.planOutfit,
                onAction: outfits.valueOrNull == null
                    ? null
                    : () => _assign(outfits.value!, _selectedDay),
              ),
              for (final plan
                  in byDate[DateTime(
                        _selectedDay.year,
                        _selectedDay.month,
                        _selectedDay.day,
                      )] ??
                      const <PlannedOutfit>[])
                _PlannedCard(
                  plan: plan,
                  outfits: outfits.valueOrNull ?? const [],
                  onRemove: () async {
                    if (plan.notificationId case final id?) {
                      await ReminderService().cancel(id);
                    }
                    await ref
                        .read(wardrobeRepositoryProvider)
                        .deletePlan(plan.id);
                    ref.invalidate(plansProvider);
                  },
                ),
              if ((byDate[DateTime(
                        _selectedDay.year,
                        _selectedDay.month,
                        _selectedDay.day,
                      )] ??
                      const <PlannedOutfit>[])
                  .isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xl),
                  child: EmptyState(
                    title: strings.noPlan,
                    subtitle: strings.tapDate,
                    action: PrimaryButton(
                      expanded: false,
                      label: strings.planOutfit,
                      onPressed: outfits.valueOrNull == null
                          ? null
                          : () => _assign(outfits.value!, _selectedDay),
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

class _PlannedCard extends StatelessWidget {
  const _PlannedCard({
    required this.plan,
    required this.outfits,
    required this.onRemove,
  });

  final PlannedOutfit plan;
  final List<Outfit> outfits;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final outfit = outfits
        .where((value) => value.id == plan.outfitId)
        .firstOrNull;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          child: Icon(
            Icons.checkroom_rounded,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        title: Text(
          outfit == null
              ? AppLocalizations.of(context)!.noSavedLooks
              : outfitNameLabel(AppLocalizations.of(context)!, outfit.name),
        ),
        subtitle: Text(
          outfit == null
              ? ''
              : occasionLabel(AppLocalizations.of(context)!, outfit.occasion),
        ),
        trailing: IconButton(
          tooltip: AppLocalizations.of(context)!.delete,
          onPressed: onRemove,
          icon: const Icon(Icons.close_rounded),
        ),
      ),
    );
  }
}
