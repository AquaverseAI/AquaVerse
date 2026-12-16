import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';
import '../../../core/models/models.dart';
import '../../../core/providers/data_providers.dart';
import '../../../core/repositories/log_repository.dart';
import '../../../shared/widgets/bottom_nav_bar.dart';
import '../../../shared/widgets/tidal_design.dart';

class DemoCheckScreen extends ConsumerStatefulWidget {
  const DemoCheckScreen({super.key});
  @override
  ConsumerState<DemoCheckScreen> createState() => _DemoCheckScreenState();
}

class _DemoCheckScreenState extends ConsumerState<DemoCheckScreen> {
  final form = GlobalKey<FormState>();
  final fields = List.generate(4, (_) => TextEditingController());
  bool saving = false;
  @override
  void dispose() {
    for (final c in fields) {
      c.dispose();
    }
    super.dispose();
  }

  double? value(int index) => double.tryParse(fields[index].text.trim());
  Future<void> save(String pond) async {
    if (saving || pond.isEmpty || !form.currentState!.validate()) return;
    if (fields.every((c) => c.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter at least one practice measurement.'),
        ),
      );
      return;
    }
    setState(() => saving = true);
    try {
      await ref
          .read(logRepositoryProvider)
          .addLog(
            PondLog(
              id: const Uuid().v4(),
              pondId: pond,
              recordedAt: DateTime.now().toUtc(),
              temperatureC: value(0),
              ph: value(1),
              dissolvedOxygenMgl: value(2),
              feedGivenKg: value(3),
            ),
          );
      if (!mounted) return;
      ref.invalidate(pondLogsProvider);
      for (final c in fields) {
        c.clear();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Check saved locally. Cloud sync status is available in your records.',
          ),
        ),
      );
      context.go('/today');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not complete save. Check your connection and records before retrying.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ponds = ref.watch(allPondsProvider);
    final pondId = ref.watch(currentPondIdProvider);
    final pond = ponds.valueOrNull?.where((p) => p.id == pondId).firstOrNull;
    final labels = [
      ('Water temperature', '°C', 50.0, Icons.thermostat_outlined),
      ('pH', 'pH', 14.0, Icons.water_drop_outlined),
      ('Dissolved oxygen', 'mg/L', 30.0, Icons.bubble_chart_outlined),
      ('Feed quantity', 'kg', 100000.0, Icons.set_meal_outlined),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily pond check'),
        leading: BackButton(onPressed: () => context.go('/today')),
      ),
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TidalEntrance(
                child: TidalPanel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'FIELD NOTES / 01',
                        style: TextStyle(
                          color: Tidal.mint,
                          letterSpacing: 2,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        pond?.name ?? 'Select a verified pond',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Practice measurements only. Leave unknown values blank.',
                        style: TextStyle(color: Color(0xFFD2F2EC)),
                      ),
                      TextButton(
                        onPressed: () => context.push('/ponds'),
                        child: const Text(
                          'My ponds →',
                          style: TextStyle(color: Tidal.mint),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              for (var i = 0; i < labels.length; i++)
                TidalEntrance(
                  order: i + 1,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextFormField(
                      controller: fields[i],
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: labels[i].$1,
                        suffixText: labels[i].$2,
                        prefixIcon: Icon(labels[i].$4),
                      ),
                      validator: (text) {
                        if (text == null || text.trim().isEmpty) return null;
                        final v = double.tryParse(text.trim());
                        if (v == null ||
                            !v.isFinite ||
                            v < 0 ||
                            v > labels[i].$3) {
                          return 'Enter a valid value (0–${labels[i].$3})';
                        }
                        return null;
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'Photo uploads and AI analysis are unavailable in this cloud demo.',
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: saving || pond == null ? null : () => save(pondId),
                icon: saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(saving ? 'Saving…' : 'Save check'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: FarmerBottomNavBar(
        currentIndex: 1,
        onTap: (i) =>
            context.go(['/today', '/log', '/ask', '/alerts', '/crop'][i]),
      ),
    );
  }
}
