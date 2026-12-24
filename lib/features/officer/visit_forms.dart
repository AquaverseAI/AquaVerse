import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/farm_store.dart';
import '../../core/models/models.dart';
import '../../core/providers/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';
import '../pond/pond_forms.dart';

class PlanVisitForm extends ConsumerStatefulWidget {
  const PlanVisitForm({super.key, required this.pondId});

  final String pondId;

  @override
  ConsumerState<PlanVisitForm> createState() => _PlanVisitFormState();
}

class _PlanVisitFormState extends ConsumerState<PlanVisitForm> {
  final _purpose = TextEditingController();
  late DateTime _at;

  @override
  void initState() {
    super.initState();
    final next = DateTime.now().add(const Duration(hours: 1));
    _at = DateTime(next.year, next.month, next.day, next.hour);
  }

  @override
  void dispose() {
    _purpose.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final purpose = _purpose.text.trim();
    await ref.read(farmStoreProvider).planVisit(
          pondId: widget.pondId,
          at: _at,
          purpose: purpose.isEmpty ? null : purpose,
        );
    if (!mounted) return;
    showSaved(context);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(l.planVisit, style: context.texts.headlineSmall),
      const SizedBox(height: 16),
      DateField(
        label: l.visitWhen,
        value: _at,
        first: DateUtils.dateOnly(DateTime.now()),
        last: DateTime.now().add(const Duration(days: 180)),
        withTime: true,
        onChanged: (at) => setState(() => _at = at!),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _purpose,
        maxLines: null,
        maxLength: 500,
        decoration: InputDecoration(labelText: l.optional(l.visitPurpose)),
      ),
      const SizedBox(height: 12),
      BusyButton(label: l.planVisit, onPressed: _save),
    ]);
  }
}

class CompleteVisitForm extends ConsumerStatefulWidget {
  const CompleteVisitForm({super.key, required this.visit});

  final FieldVisit visit;

  @override
  ConsumerState<CompleteVisitForm> createState() => _CompleteVisitFormState();
}

class _CompleteVisitFormState extends ConsumerState<CompleteVisitForm> {
  final _form = GlobalKey<FormState>();
  final _seen = TextEditingController();
  final _advice = TextEditingController();
  DateTime? _followUp;

  @override
  void dispose() {
    _seen.dispose();
    _advice.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final advice = _advice.text.trim();
    await ref.read(farmStoreProvider).completeVisit(
          widget.visit,
          observations: _seen.text.trim(),
          recommendations: advice.isEmpty ? null : advice,
          followUpOn: _followUp,
        );
    if (!mounted) return;
    showSaved(context);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.completeVisit, style: context.texts.headlineSmall),
        const SizedBox(height: 16),
        TextFormField(
          controller: _seen,
          minLines: 3,
          maxLines: null,
          decoration: InputDecoration(labelText: l.observations, alignLabelWithHint: true),
          validator: (t) => (t ?? '').trim().isEmpty ? l.required : null,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _advice,
          minLines: 2,
          maxLines: null,
          decoration: InputDecoration(
            labelText: l.optional(l.recommendations),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 14),
        DateField(
          label: l.optional(l.followUp),
          value: _followUp,
          first: DateTime.now(),
          last: DateTime.now().add(const Duration(days: 180)),
          canClear: true,
          onChanged: (d) => setState(() => _followUp = d),
        ),
        const SizedBox(height: 20),
        BusyButton(label: l.completeVisit, onPressed: _save),
      ]),
    );
  }
}

const _taskKinds = ['aeration', 'feeding', 'water_exchange', 'sampling', 'other'];

class GiveTaskForm extends ConsumerStatefulWidget {
  const GiveTaskForm({super.key, required this.pondId});

  final String pondId;

  @override
  ConsumerState<GiveTaskForm> createState() => _GiveTaskFormState();
}

class _GiveTaskFormState extends ConsumerState<GiveTaskForm> {
  final _form = GlobalKey<FormState>();
  final _what = TextEditingController();
  String _kind = _taskKinds.first;
  DateTime? _due;

  @override
  void dispose() {
    _what.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await ref.read(farmStoreProvider).createIntervention(
          pondId: widget.pondId,
          kind: _kind,
          instructions: _what.text.trim(),
          dueAt: _due,
        );
    if (!mounted) return;
    showSaved(context);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.giveTask, style: context.texts.headlineSmall),
        const SizedBox(height: 16),
        Text(l.taskKind, style: context.texts.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final kind in _taskKinds)
            ChoiceChip(
              label: Text(l.taskKindName(kind)),
              selected: kind == _kind,
              onSelected: (_) {
                Haptic.select.play();
                setState(() => _kind = kind);
              },
            ),
        ]),
        const SizedBox(height: 16),
        TextFormField(
          controller: _what,
          minLines: 2,
          maxLines: null,
          decoration: InputDecoration(labelText: l.instructions, alignLabelWithHint: true),
          validator: (t) => (t ?? '').trim().isEmpty ? l.required : null,
        ),
        const SizedBox(height: 14),
        DateField(
          label: l.optional(l.visitWhen),
          value: _due,
          first: DateTime.now(),
          last: DateTime.now().add(const Duration(days: 60)),
          withTime: true,
          canClear: true,
          onChanged: (d) => setState(() => _due = d),
        ),
        const SizedBox(height: 20),
        BusyButton(label: l.giveTask, onPressed: _save),
      ]),
    );
  }
}

/// Something an officer asked a farmer to do.
class TaskPanel extends ConsumerWidget {
  const TaskPanel(this.entry, {super.key, required this.canResolve, this.pondName});

  final Entry<Intervention> entry;
  final bool canResolve;
  final String? pondName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l;
    final task = entry.value;
    final store = ref.read(farmStoreProvider);
    final isOpen = task.status == 'open';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SizedBox(width: double.infinity),
          Text(
            [?pondName, l.taskKindName(task.kind)].join(': '),
            style: context.texts.titleMedium,
          ),
          Text(task.instructions, style: context.texts.bodyLarge),
          const SizedBox(height: 4),
          Text(
            [
              switch (task.status) {
                'open' => l.taskOpen,
                'done' => l.taskDone,
                _ => l.taskDeclined,
              },
              if (isOpen && task.dueAt != null) l.dueBy(context.dateTime(task.dueAt!)),
              ?task.outcomeNote,
            ].join(', '),
            style: context.texts.bodySmall,
          ),
          SendState(entry.state),
          if (canResolve && isOpen) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(
                onPressed: () => store.resolveIntervention(task.id, done: true),
                child: Text(l.markDone),
              ),
              TextButton(
                onPressed: () => store.resolveIntervention(task.id, done: false),
                child: Text(l.cannotDo),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}
