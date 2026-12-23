import 'dart:async';

import 'package:flutter/material.dart';

import 'theme.dart';

/// Each item is a read-only check. Never display native errors, addresses or keys.
class ConnectionChecks extends StatefulWidget {
  const ConnectionChecks({super.key, required this.api, required this.helper});

  final Future<bool> Function() api, helper;

  @override
  State<ConnectionChecks> createState() => _ConnectionChecksState();
}

class _ConnectionChecksState extends State<ConnectionChecks> {
  bool? api, helper;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<bool> _check(Future<bool> Function() check) async {
    try {
      return await check().timeout(const Duration(seconds: 8));
    } catch (_) {
      return false;
    }
  }

  void _run() {
    setState(() {
      api = null;
      helper = null;
    });
    unawaited(_check(widget.api).then((ok) {
      if (mounted) setState(() => api = ok);
    }));
    unawaited(_check(widget.helper).then((ok) {
      if (mounted) setState(() => helper = ok);
    }));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Connection checks'),
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: SizedBox(
            width: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _row('SecureWave API', api,
                    'Check your internet connection and try again. The service may be down.'),
                const SizedBox(height: 20),
                _row('Linux WireGuard helper', helper,
                    'Sign out of Linux and back in after installation. If this persists, repair the SecureWave package and check both services.'),
                const SizedBox(height: 20),
                Text('These checks leave your VPN connection unchanged.',
                    style: AppTheme.caption),
              ],
            )),
        actions: [
          TextButton(
              onPressed: api == null || helper == null ? null : _run,
              child: const Text('Run again')),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done')),
        ],
      );

  Widget _row(String title, bool? ok, String advice) => Semantics(
        liveRegion: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(
              switch (ok) {
                null => Icons.hourglass_empty,
                true => Icons.check_circle_outline,
                false => Icons.error_outline
              },
              size: 20,
              color: switch (ok) {
                null => AppTheme.textSecondary,
                true => AppTheme.connected,
                false => AppTheme.warning
              }),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                Text(title, style: AppTheme.button),
                const SizedBox(height: 4),
                Text(
                    switch (ok) {
                      null => 'Checking…',
                      true => 'Ready',
                      false => advice
                    },
                    style: AppTheme.smallBody),
              ])),
        ]),
      );
}
