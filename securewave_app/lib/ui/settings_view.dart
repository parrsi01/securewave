import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/account_usage.dart';
import 'brand.dart';
import 'monthly_usage.dart';
import 'theme.dart';

/// Read-only account and VPN summaries; scrolling is a small-window fallback.
class SettingsView extends StatelessWidget {
  const SettingsView(
      {super.key,
      required this.store,
      required this.location,
      required this.connectionStatus,
      required this.onBack,
      this.onChecks,
      this.testing = false,
      this.refreshingDisabled = false,
      required this.onRefresh});
  final bool refreshingDisabled, testing;
  final VoidCallback? onChecks;
  final AccountUsageStore store;
  final String location, connectionStatus;
  final VoidCallback onBack, onRefresh;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onBack},
      child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: AppTheme.backgroundSecondary,
              title: Text('Settings', style: AppTheme.wordmark),
              actions: [
                if (MediaQuery.sizeOf(context).width >= 640 &&
                    MediaQuery.textScalerOf(context).scale(16) < 24)
                  TextButton.icon(
                      onPressed: onChecks,
                      icon: const Icon(Icons.troubleshoot_outlined, size: 20),
                      label: const Text('Connection checks'))
                else
                  IconButton(
                      tooltip: 'Connection checks',
                      onPressed: onChecks,
                      icon: const Icon(Icons.troubleshoot_outlined)),
                const SizedBox(width: 12),
              ],
              leading: MergeSemantics(
                  child: Semantics(
                      label: 'Back to VPN',
                      button: true,
                      child: IconButton(
                          tooltip: 'Back to VPN',
                          onPressed: onBack,
                          icon: const Icon(Icons.arrow_back)))),
            ),
            body: SafeArea(child: LayoutBuilder(builder: (context, viewport) {
              final padding = AppTheme.outerPadding(viewport.maxWidth);
              final wide = viewport.maxWidth >= 760 &&
                  MediaQuery.textScalerOf(context).scale(16) / 16 < 1.5;
              final account = _section('Account', Icons.person_outline, [
                _row(
                    context,
                    'Email',
                    store.summary?.email ??
                        (store.loading ? 'Loading account…' : 'Unavailable')),
                _row(context, 'Account type',
                    store.summary?.planName ?? 'Unavailable'),
              ]);
              final vpn = _section('VPN', Icons.shield_outlined, [
                _row(context, 'Location', location),
                _row(context, 'Connection', connectionStatus),
                _row(context, 'Protocol', 'WireGuard'),
                _row(context, 'App version', '1.0.0'),
              ]);
              return SingleChildScrollView(
                padding:
                    EdgeInsets.symmetric(horizontal: padding, vertical: 16),
                child: Center(
                    child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 940),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (testing) ...[
                          const TestNotice(),
                          const SizedBox(height: 12)
                        ],
                        if (wide) const SizedBox(height: 24),
                        if (wide)
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: account),
                                const SizedBox(width: 48),
                                Expanded(child: vpn),
                              ])
                        else ...[account, const SizedBox(height: 16), vpn],
                        SizedBox(height: wide ? 28 : 16),
                        const Divider(),
                        const SizedBox(height: 12),
                        MonthlyUsageView(
                            store: store,
                            onRefresh: onRefresh,
                            compact: true,
                            disabled: refreshingDisabled),
                        const SizedBox(height: 16),
                        Text(
                            'Upload and download count toward your allowance. Usage stays saved after disconnecting or signing out.',
                            style: AppTheme.smallBody),
                      ]),
                )),
              );
            })),
          )));

  Widget _section(String title, IconData icon, List<Widget> rows) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(icon, color: AppTheme.accentPrimary, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: AppTheme.sectionTitle)),
          ]),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 14),
          ...rows
        ],
      );

  Widget _row(BuildContext context, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: LayoutBuilder(builder: (context, constraints) {
          final stacked = constraints.maxWidth < 280 ||
              MediaQuery.textScalerOf(context).scale(16) / 16 >= 1.5;
          final name = Text(label,
              style:
                  AppTheme.smallBody.copyWith(color: AppTheme.textSecondary));
          final content = SelectableText(value, style: AppTheme.body);
          return stacked
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [name, const SizedBox(height: 4), content])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 104, child: name),
                  const SizedBox(width: 12),
                  Expanded(child: content),
                ]);
        }),
      );
}
