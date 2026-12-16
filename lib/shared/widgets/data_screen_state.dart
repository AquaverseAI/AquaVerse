import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import 'loading_state_widget.dart';
import 'empty_state_widget.dart';
import 'error_state_widget.dart';

/// A scrollable, accessible presentation for blocking data states.
class DataScreenState extends StatelessWidget {
  final bool loading;
  final bool error;
  final String emptyTitle;
  final VoidCallback onRetry;
  const DataScreenState({
    super.key,
    required this.loading,
    required this.error,
    required this.emptyTitle,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.hasBoundedHeight
                  ? constraints.maxHeight
                  : 0,
            ),
            child: loading
                ? Semantics(
                    label: l10n.loading,
                    liveRegion: true,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: LoadingStateWidget(count: 3),
                    ),
                  )
                : error
                ? ErrorStateWidget(
                    title: l10n.dataUnavailable,
                    detail: l10n.networkError,
                    onRetry: onRetry,
                  )
                : EmptyStateWidget(
                    title: emptyTitle,
                    ctaLabel: l10n.retry,
                    onCta: onRetry,
                  ),
          ),
        );
      },
    );
  }
}
