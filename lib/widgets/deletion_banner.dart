import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../providers/profile_provider.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../utils.dart';
import 'ui/app_icons.dart';

/// Warning shown while an account is in its 30-day deletion grace period,
/// with the one-tap "Keep my account" restore action.
class DeletionBanner extends ConsumerWidget {
  const DeletionBanner({super.key, required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = profile.deletionDueAt;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CluvoTheme.warningTint,
        borderRadius: BorderRadius.circular(CluvoTheme.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                AppIcons.warning,
                color: CluvoTheme.warning,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Account scheduled for deletion',
                  style: CluvoTheme.body(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: CluvoTheme.ink,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            due != null
                ? 'Your account will be permanently deleted on '
                      '${formatDate(due.toIso8601String())}. '
                      'Log in any time before then to cancel.'
                : 'Your account is scheduled for permanent deletion.',
            style: CluvoTheme.body(
              fontSize: 14,
              color: CluvoTheme.muted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: CluvoTheme.ink,
                foregroundColor: CluvoTheme.white,
                minimumSize: const Size(0, 46),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(CluvoTheme.radiusPill),
                ),
              ),
              onPressed: () => _cancelAccountDeletion(context, ref),
              icon: const Icon(AppIcons.save, size: 16),
              label: const Text('Keep my account'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelAccountDeletion(
    BuildContext context,
    WidgetRef ref,
  ) async {
    try {
      final res = await supabase.functions.invoke(
        'cancel-account-deletion',
        body: {'source': 'mobile'},
      );
      if (res.data?['success'] == true) {
        ref.invalidate(profileProvider);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Welcome back — your account is kept.'),
          ),
        );
      } else {
        final msg =
            res.data?['error'] as String? ??
            'Could not restore your account. Please contact support.';
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(msg)));
        }
      }
    } catch (e) {
      final msg = e is FunctionException && e.details is Map
          ? ((e.details as Map)['error'] as String? ??
                'Could not restore your account.')
          : 'Could not restore your account. Please try again.';
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }
}
