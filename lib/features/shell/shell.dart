import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/farm_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';

typedef Destination = (IconData, IconData, String Function(AppLocalizations));

final farmerDestinations = <Destination>[
  (Icons.wb_sunny_outlined, Icons.wb_sunny, (l) => l.navToday),
  (Icons.water_outlined, Icons.water, (l) => l.navPonds),
  (Icons.photo_camera_outlined, Icons.photo_camera, (l) => l.navPhoto),
  (Icons.mic_none_rounded, Icons.mic_rounded, (l) => l.navAsk),
  (Icons.set_meal_outlined, Icons.set_meal, (l) => l.navCrop),
];

final officerDestinations = <Destination>[
  (Icons.map_outlined, Icons.map, (l) => l.navOverview),
  (Icons.water_outlined, Icons.water, (l) => l.navFarms),
  (Icons.low_priority_rounded, Icons.low_priority_rounded, (l) => l.navTriage),
  (Icons.event_outlined, Icons.event, (l) => l.navVisits),
  (Icons.mic_none_rounded, Icons.mic_rounded, (l) => l.navAssistant),
];

class Shell extends StatelessWidget {
  const Shell({super.key, required this.tabs, required this.destinations});

  final StatefulNavigationShell tabs;
  final List<Destination> destinations;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: tabs,
        // Five words share the width, so they cannot grow much without breaking.
        bottomNavigationBar: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.05,
          child: NavigationBar(
            selectedIndex: tabs.currentIndex,
            onDestinationSelected: (i) {
              Haptic.select.play();
              tabs.goBranch(i, initialLocation: i == tabs.currentIndex);
            },
            destinations: [
              for (final (icon, selected, label) in destinations)
                NavigationDestination(
                  icon: Icon(icon),
                  selectedIcon: Icon(selected),
                  label: label(context.l),
                ),
            ],
          ),
        ),
      );
}

/// Notifications and settings, on every main tab.
class ShellActions extends ConsumerWidget {
  const ShellActions({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(
        tooltip: context.l.notificationsTitle,
        onPressed: () => context.push('/notifications'),
        icon: Badge(
          isLabelVisible: unread > 0,
          label: Text(unread > 99 ? '99+' : '$unread', textScaler: TextScaler.noScaling),
          child: const Icon(Icons.notifications_none_rounded),
        ),
      ),
      IconButton(
        tooltip: context.l.settingsTitle,
        onPressed: () => context.push('/settings'),
        icon: const Icon(Icons.settings_outlined),
      ),
    ]);
  }
}
