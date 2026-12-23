import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import 'theme.dart';

/// Each item is a read-only check. Never display native errors, addresses or keys.
class ConnectionChecks extends StatefulWidget {
  const ConnectionChecks(
      {super.key,
      required this.api,
      required this.helper,
      this.server,
      this.testing = false});

  final Future<bool> Function() api, helper;
  final Future<bool> Function()? server;
  final bool testing;

  @override
  State<ConnectionChecks> createState() => _ConnectionChecksState();
}

class _ConnectionChecksState extends State<ConnectionChecks> {
  bool? api, helper, server;
  String? serverAdvice;

  Future<void> _serverCheck(Future<bool> Function() check) async {
    var found = false;
    String? advice;
    try {
      found = await check().timeout(const Duration(seconds: 8));
      if (!found) {
        advice = widget.testing
            ? 'This test service has no VPN server. Open the installed app to use the live service.'
            : 'No WireGuard server is available for this account. Try again later.';
      }
    } catch (error) {
      advice = error is ApiException && error.unauthorized
          ? 'Your session has expired. Sign in again.'
          : 'Could not check server availability. Try again.';
    }
    if (mounted) {
      setState(() {
        server = found;
        serverAdvice = advice;
      });
    }
  }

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
      server = null;
      serverAdvice = null;
    });
    if (widget.server != null) unawaited(_serverCheck(widget.server!));
    unawaited(_check(widget.api).then((ok) {
      if (mounted) setState(() => api = ok);
    }));
    unawaited(_check(widget.helper).then((ok) {
      if (mounted) setState(() => helper = ok);
    }));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Connection checks',
            style: AppTheme.type(23, 600, 1.25, spacing: -.3)),
        scrollable: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: SizedBox(
            width: 360,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _row(widget.testing ? 'Test API' : 'SecureWave API', api,
                    'Check your internet connection and try again. The service may be down.'),
                const SizedBox(height: 20),
                _row('Linux WireGuard helper', helper,
                    'Sign out of Linux and back in after installation. If this persists, repair the SecureWave package and check both services.'),
                const SizedBox(height: 20),
                if (widget.server != null) ...[
                  _row('WireGuard server', server, serverAdvice ?? '',
                      success: 'Available for this account'),
                  const SizedBox(height: 20),
                ],
                Text('These checks leave your VPN connection unchanged.',
                    style: AppTheme.caption),
              ],
            )),
        actions: [
          TextButton(
              onPressed: api == null ||
                      helper == null ||
                      (widget.server != null && server == null)
                  ? null
                  : _run,
              child: const Text('Run again')),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done')),
        ],
      );

  Widget _row(String title, bool? ok, String advice,
          {String success = 'Ready'}) =>
      Semantics(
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
                      true => success,
                      false => advice
                    },
                    style: AppTheme.smallBody),
              ])),
        ]),
      );
}
