import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/auth_provider.dart';
import '../../providers/fleet_provider.dart';

/// Displays the confirmation dialog and signs the user out cleanly,
/// clearing cached fleet state before calling [AuthNotifier.logout].
Future<void> confirmAndLogout(BuildContext context, WidgetRef ref) async {
  final bool isDark = Theme.of(context).brightness == Brightness.dark;
  final bool? confirm = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => Dialog(
      backgroundColor: isDark ? const Color(0xFF1E2235) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Logout',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Are you sure you want to logout?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF374151),
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              thickness: 1,
              color: isDark ? const Color(0xFF2E384D) : const Color(0xFFE5E7EB),
            ),
            Row(
              children: <Widget>[
                Expanded(
                  child: InkWell(
                    onTap: () => Navigator.pop(ctx, false),
                    child: Container(
                      height: 50,
                      alignment: Alignment.center,
                      child: Text(
                        'No',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFF374151),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 1,
                  height: 50,
                  color: isDark
                      ? const Color(0xFF2E384D)
                      : const Color(0xFFE5E7EB),
                ),
                Expanded(
                  child: InkWell(
                    onTap: () => Navigator.pop(ctx, true),
                    child: Container(
                      height: 50,
                      alignment: Alignment.center,
                      child: Text(
                        'Yes',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFFCBD5E1)
                              : const Color(0xFF374151),
                        ),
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
  );

  if (confirm != true || !context.mounted) return;

  await Future<void>.delayed(const Duration(milliseconds: 150));
  if (!context.mounted) return;

  ref.read(fleetProvider.notifier).clear();
  await ref.read(authProvider.notifier).logout();
}
