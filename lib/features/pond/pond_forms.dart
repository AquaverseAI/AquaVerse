import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/parameters.dart';
import '../../core/providers/providers.dart';
import '../../core/session/session.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/format.dart';
import '../../shared/haptics.dart';
import '../../shared/widgets/common.dart';

const _decimal = TextInputType.numberWithOptions(decimal: true);

/// Null when empty; throws [FormatException] for anything but a number. A comma
/// is refused: "1,500" could mean either 1500 or 1.5.
double? parseNumber(String text) => text.trim().isEmpty ? null : double.parse(text.trim());

String? Function(String?) numberIn(BuildContext context, double min, double max) => (text) {
      final double? value;
      try {
        value = parseNumber(text ?? '');
      } on FormatException {
        return context.l.numberInvalid;
      }
      return value == null || (value >= min && value <= max)
          ? null
          : context.l.outOfRange(trim(min), trim(max));
    };

class SpeciesChoice extends StatelessWidget {
  const SpeciesChoice({super.key, required this.value, required this.onChanged});

  final Species value;
  final ValueChanged<Species> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final species in Species.values)
          ChoiceChip(
            label: Text(species.label(context.l)),
            selected: species == value,
            onSelected: (_) {
              Haptic.select.play();
              onChanged(species);
            },
          ),
      ]);
}

class NewPondForm extends ConsumerStatefulWidget {
  const NewPondForm({super.key});

  @override
  ConsumerState<NewPondForm> createState() => _NewPondFormState();
}

class _NewPondFormState extends ConsumerState<NewPondForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _area = TextEditingController();
  final _depth = TextEditingController();
  var _species = Species.vannamei;

  @override
  void dispose() {
    _name.dispose();
    _area.dispose();
    _depth.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final user = ref.read(sessionProvider).user!;
    final id = await ref.read(farmStoreProvider).createPond(
          name: _name.text.trim(),
          district: user.district ?? '',
          village: user.village,
          species: _species.key,
          areaHectares: parseNumber(_area.text),
          depthMeters: parseNumber(_depth.text),
        );
    if (!mounted) return;
    showSaved(context);
    Navigator.pop(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.addPond, style: context.texts.headlineSmall),
        const SizedBox(height: 16),
        TextFormField(
          controller: _name,
          decoration: InputDecoration(labelText: l.pondName),
          validator: (t) => (t ?? '').trim().isEmpty ? l.required : null,
        ),
        const SizedBox(height: 16),
        Text(l.species, style: context.texts.titleSmall),
        const SizedBox(height: 8),
        SpeciesChoice(value: _species, onChanged: (s) => setState(() => _species = s)),
        const SizedBox(height: 16),
        TextFormField(
          controller: _area,
          keyboardType: _decimal,
          decoration: InputDecoration(labelText: l.optional(l.areaHectares)),
          validator: numberIn(context, 0.001, 1000),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _depth,
          keyboardType: _decimal,
          decoration: InputDecoration(labelText: l.optional(l.depthMeters)),
          validator: numberIn(context, 0.1, 20),
        ),
        const SizedBox(height: 20),
        BusyButton(label: l.addPond, onPressed: _save),
      ]),
    );
  }
}

class StartCropForm extends ConsumerStatefulWidget {
  const StartCropForm({super.key, required this.pondId, this.species});

  final String pondId;
  final String? species;

  @override
  ConsumerState<StartCropForm> createState() => _StartCropFormState();
}

class _StartCropFormState extends ConsumerState<StartCropForm> {
  final _form = GlobalKey<FormState>();
  final _count = TextEditingController();
  late var _species = Species.of(widget.species);
  var _date = DateTime.now();

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await ref.read(farmStoreProvider).startCrop(
          pondId: widget.pondId,
          species: _species.key,
          stockingDate: _date,
          stocked: parseNumber(_count.text)?.round(),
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
        Text(l.startCrop, style: context.texts.headlineSmall),
        const SizedBox(height: 16),
        Text(l.species, style: context.texts.titleSmall),
        const SizedBox(height: 8),
        SpeciesChoice(value: _species, onChanged: (s) => setState(() => _species = s)),
        const SizedBox(height: 16),
        DateField(
          label: l.stockingDate,
          value: _date,
          first: DateTime.now().subtract(const Duration(days: 400)),
          last: DateTime.now(),
          onChanged: (d) => setState(() => _date = d!),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _count,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: l.optional(l.stockCount)),
          validator: numberIn(context, 1, 100000000),
        ),
        const SizedBox(height: 20),
        BusyButton(label: l.startCrop, onPressed: _save),
      ]),
    );
  }
}

class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.first,
    required this.last,
    required this.onChanged,
    this.withTime = false,
    this.canClear = false,
  });

  final String label;
  final DateTime? value;
  final DateTime first, last;
  final bool withTime;
  final bool canClear;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final start = value ?? first;
    final day = await showDatePicker(
      context: context,
      initialDate: start.isBefore(first) ? first : start,
      firstDate: first,
      lastDate: last,
    );
    if (day == null || !context.mounted) return;
    if (!withTime) return onChanged(day);
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(start));
    if (time != null) onChanged(DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _pick(context),
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: canClear && value != null
                ? IconButton(
                    tooltip: context.l.clear,
                    onPressed: () => onChanged(null),
                    icon: const Icon(Icons.close),
                  )
                : const Icon(Icons.calendar_today_outlined),
          ),
          child: value == null
              ? null
              : Text(
                  withTime ? context.dateTime(value!) : context.date(value!),
                  style: context.texts.bodyLarge,
                ),
        ),
      );
}
