import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/providers.dart';

class AccountDeletionTile extends ConsumerStatefulWidget {
  final bool tamil;
  const AccountDeletionTile({super.key, required this.tamil});
  @override
  ConsumerState<AccountDeletionTile> createState() =>
      _AccountDeletionTileState();
}

class _AccountDeletionTileState extends ConsumerState<AccountDeletionTile> {
  bool busy = false;
  String tr(String en, String ta) => widget.tamil ? ta : en;
  Future<void> open() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final api = ref.read(dioProvider);
      final status = await api.get<Map<String, dynamic>>(
        '/v1/account/deletion-request',
      );
      if (!mounted) return;
      final pending = status.data?['status'] == 'pending';
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Account deletion', 'கணக்கு நீக்கம்')),
          content: Text(
            pending
                ? tr(
                    'Your request is pending review. Your data has not been deleted yet.',
                    'உங்கள் கோரிக்கை பரிசீலனையில் உள்ளது. தரவு இன்னும் நீக்கப்படவில்லை.',
                  )
                : tr(
                    'Request deletion of your account and associated personal data. Shared farm records and retention obligations must be reviewed. This request does not immediately erase data. Sync any unsaved records first.',
                    'கணக்கு மற்றும் தனிப்பட்ட தரவு நீக்கத்தைக் கோரலாம். பகிரப்பட்ட பண்ணைப் பதிவுகள் பரிசீலிக்கப்படும். உடனடியாக தரவு நீக்கப்படாது. சேமிக்காத பதிவுகளை முதலில் ஒத்திசைக்கவும்.',
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Close', 'மூடு')),
            ),
            if (!pending)
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(tr('Submit request', 'கோரிக்கை அனுப்பு')),
              ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
      final result = await api.post<Map<String, dynamic>>(
        '/v1/account/deletion-request',
        data: {'confirm': true},
      );
      if (!mounted) return;
      if (result.data?['status'] != 'pending') {
        throw StateError('Unconfirmed request');
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Deletion request received. Awaiting review.',
              'கோரிக்கை பெறப்பட்டது. பரிசீலனை நிலுவையில் உள்ளது.',
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Request not confirmed. Please retry online.',
                'கோரிக்கை உறுதியாகவில்லை. இணையத்தில் மீண்டும் முயற்சிக்கவும்.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.delete_outline),
    title: Text(tr('Request account deletion', 'கணக்கு நீக்கக் கோரிக்கை')),
    subtitle: Text(
      tr(
        'View or submit a deletion request',
        'நீக்கக் கோரிக்கையைப் பார்க்க அல்லது அனுப்ப',
      ),
    ),
    trailing: busy
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.chevron_right),
    enabled: !busy,
    onTap: open,
  );
}
