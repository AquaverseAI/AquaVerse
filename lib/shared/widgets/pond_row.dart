import 'package:flutter/material.dart';

import '../../core/data/farm_store.dart';
import '../../core/data/parameters.dart';
import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';
import '../format.dart';
import 'common.dart';
import 'pond_section.dart';

/// One pond in a list.
class PondRow extends StatelessWidget {
  const PondRow({
    super.key,
    required this.entry,
    required this.now,
    required this.onTap,
    this.showOwner = false,
  });

  final Entry<PondSummary> entry;
  final DateTime now;
  final VoidCallback onTap;
  final bool showOwner;

  @override
  Widget build(BuildContext context) {
    final pond = entry.value;
    final oxygen = pond.latest[Parameter.oxygen.key];
    final place = [
      if (showOwner) ?pond.ownerName,
      ?pond.pond.village,
    ].join(', ');
    return Panel(
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 84,
          child: PondSection(summary: pond, now: now, height: 60, showLabels: false),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(pond.pond.name, style: context.texts.titleMedium),
            if (place.isNotEmpty) Text(place, style: context.texts.bodySmall),
            const SizedBox(height: 6),
            Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              StatusLabel(pond.statusAt(now)),
              if (oxygen != null)
                Text(
                  '${Parameter.oxygen.format(oxygen.value)}, ${context.l.ago(oxygen.recordedAt, now)}',
                  style: context.texts.bodySmall,
                ),
            ]),
            SendState(entry.state),
          ]),
        ),
      ]),
    );
  }
}
