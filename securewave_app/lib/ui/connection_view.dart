import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/vpn_service.dart' show VpnStatus;
import 'auth_form.dart';
import 'brand.dart';
import 'theme.dart';
import 'transfer_summary.dart';

/// An explicit presentation mapping. Unrecognized native output is never shown.
String safeVpnMessage(String message, {required bool canDisconnect}) {
  const safe = {
    'The VPN is controlled by another SecureWave window.',
    'Could not verify VPN status. Check the Linux helper and keyring.',
    'Unlock your Linux keyring and try again.',
    'SecureWave took too long to respond. Try again.',
    'SecureWave rejected the VPN request. Check for an app update.',
    'Too many attempts. Wait a moment and try again.',
    'No VPN server is available. Try again later.',
    'This test service has no WireGuard server. Open the installed SecureWave app and sign in to the live service.',
    'Could not check WireGuard availability.',
    'SecureWave could not set up WireGuard on the server. Try again later.',
    'Check your plan and device limit before connecting.',
    'This device could not be registered. Check your account or contact support.',
  };
  if (safe.contains(message)) return message;
  const known = {
    'Could not verify internet connectivity and public egress.':
        'Check your internet connection. SecureWave could not verify the public IP.',
    'WireGuard tools are not installed on this Linux system.':
        'Install wireguard-tools, then run Connection checks in Settings.',
    'Your 5 GB monthly allowance is used. It renews next month (UTC).':
        'Your 5 GB monthly allowance is used. It renews next month (UTC).',
    'Unable to reach SecureWave. Check your connection and try again.':
        'Unable to reach SecureWave. Check your connection and try again.',
    'SecureWave server error.': 'SecureWave server error.',
    'The Linux WireGuard helper is unavailable.':
        'The Linux WireGuard helper is unavailable. Run Connection checks in Settings.',
    'SecureWave VPN is available on Linux only.':
        'SecureWave VPN is available on Linux only.',
    'The previous VPN session could not be verified.':
        'The previous VPN session could not be verified.',
    'Could not safely restore the normal internet connection.':
        'SecureWave could not safely restore normal internet access.',
    'Normal internet access was not restored after disconnect.':
        'SecureWave could not safely restore normal internet access.',
    'Could not disconnect the WireGuard tunnel.':
        'SecureWave could not safely restore normal internet access.',
    'WireGuard interface is not active.':
        'The VPN connection could not be verified.',
    'The expected WireGuard peer is not configured.':
        'The VPN connection could not be verified.',
    'WireGuard has no recent peer handshake.':
        'The VPN connection could not be verified.',
    'WireGuard interface counters are unavailable.':
        'The VPN connection could not be verified.',
    'WireGuard traffic counters are unavailable.':
        'The VPN connection could not be verified.',
    'The VPN internet route is not active.':
        'The VPN connection could not be verified.',
    'VPN egress did not change.': 'The VPN connection could not be verified.',
  };
  return known[message] ??
      (canDisconnect
          ? 'SecureWave couldn’t complete disconnection.'
          : 'SecureWave couldn’t establish the VPN connection.');
}

/// Receives authoritative Home values; does not own or infer VPN state.
class ConnectionView extends StatelessWidget {
  const ConnectionView({
    super.key,
    required this.status,
    required this.canDisconnect,
    required this.transitioning,
    required this.serverLabel,
    required this.download,
    required this.upload,
    required this.countersAvailable,
    required this.onToggle,
    required this.onLogout,
    this.error,
    this.recordingNotice,
    this.monthlyUsage,
    this.onSettings,
    this.onChecks,
    this.testing = false,
    this.checking = false,
    this.noHistory = false,
    this.downRate,
    this.upRate,
    this.sessionLabel = 'Session transfer',
  });
  final bool checking, noHistory;
  final String? downRate, upRate;
  final VpnStatus status;
  final bool canDisconnect;
  final bool transitioning;
  final String serverLabel;
  final String download;
  final String upload;
  final bool countersAvailable;
  final VoidCallback onToggle;
  final VoidCallback onLogout;
  final String? error;
  final String? recordingNotice;
  final Widget? monthlyUsage;
  final VoidCallback? onSettings, onChecks;
  final bool testing;
  final String sessionLabel;

  String get action => checking
      ? 'Checking'
      : switch (status) {
          VpnStatus.connecting => 'Connecting',
          VpnStatus.disconnecting => 'Disconnecting',
          _ => canDisconnect
              ? 'Disconnect'
              : status == VpnStatus.error
                  ? 'Try again'
                  : 'Connect',
        };

  String get headline => checking
      ? 'Checking VPN'
      : switch (status) {
          VpnStatus.disconnected => 'Disconnected',
          VpnStatus.connecting => 'Connecting',
          VpnStatus.connected => 'Connected',
          VpnStatus.disconnecting => 'Disconnecting',
          VpnStatus.error => 'Connection error',
        };

  Color get stateColor => switch (status) {
        VpnStatus.connected => AppTheme.connected,
        VpnStatus.error => AppTheme.error,
        VpnStatus.disconnected => AppTheme.disconnected,
        _ => AppTheme.textPrimary,
      };

  String get productLabel {
    final label = serverLabel.trim();
    return label.isEmpty || RegExp(r'[\x00-\x1f\x7f]').hasMatch(label)
        ? 'SecureWave Network'
        : label;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: LayoutBuilder(builder: (context, viewport) {
          final width = viewport.maxWidth;
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final wide = width >= 640 && scale < (width < 800 ? 1.2 : 1.5);
          final tight = width < 760 || viewport.maxHeight < 620;
          final padding = AppTheme.outerPadding(width);
          final header = Padding(
            padding: EdgeInsets.symmetric(
                horizontal: padding, vertical: tight ? 4 : 8),
            child: Row(children: [
              const Expanded(child: BrandWordmark()),
              if (onSettings != null)
                if (wide)
                  TextButton.icon(
                      onPressed: onSettings,
                      icon: const Icon(Icons.settings_outlined, size: 19),
                      label: const Text('Settings'))
                else
                  IconButton(
                      tooltip: 'Settings',
                      onPressed: onSettings,
                      icon: const Icon(Icons.settings_outlined)),
              if (wide) const SizedBox(width: 12),
              TextButton(
                key: const ValueKey('logout'),
                onPressed: transitioning ? null : onLogout,
                child: width < 480 || scale >= 1.5
                    ? const Tooltip(
                        message: 'Log out', child: Icon(Icons.logout, size: 20))
                    : const Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.logout, size: 19),
                        SizedBox(width: 8),
                        Text('Log out')
                      ]),
              ),
            ]),
          );
          final control = Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
                padding: EdgeInsets.symmetric(horizontal: padding),
                child: Semantics(
                  key: const ValueKey('vpn-state'),
                  liveRegion: true,
                  label: status == VpnStatus.error
                      ? 'VPN connection error.'
                      : 'VPN ${headline.toLowerCase()}.',
                  excludeSemantics: true,
                  child: AnimatedSwitcher(
                    duration: AppTheme.reduceMotion(context)
                        ? Duration.zero
                        : AppTheme.stateDuration,
                    child: Text(headline,
                        key: ValueKey(headline),
                        textAlign: TextAlign.center,
                        style: AppTheme.type(
                            wide
                                ? (width < 800 ? 26 : 32)
                                : (width < 380 && scale > 1.5 ? 19 : 24),
                            600,
                            1.2,
                            spacing: -.7,
                            color: status == VpnStatus.disconnected
                                ? AppTheme.textPrimary
                                : stateColor)),
                  ),
                )),
            SizedBox(height: wide ? 28 : 12),
            Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                      left: 0,
                      right: 0,
                      height: wide ? 228 : 165,
                      child:
                          WaveArtwork(active: status == VpnStatus.connected)),
                  SizedBox(
                      width: double.infinity,
                      child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: padding),
                          child: _ConnectionControl(
                            status: status,
                            action: action,
                            compact: width < 640,
                            disabled: transitioning,
                            onPressed: onToggle,
                            baseDiameter: monthlyUsage == null
                                ? null
                                : wide
                                    ? (width >= 1100 ? 208 : 180)
                                    : 148,
                          ))),
                ]),
            if (error != null) ...[
              const SizedBox(height: 16),
              Padding(
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: UiFeedback(safeVpnMessage(error!,
                          canDisconnect: canDisconnect)))),
            ],
            if (onChecks != null) ...[
              SizedBox(height: wide ? 20 : 4),
              TextButton.icon(
                  onPressed: transitioning ? null : onChecks,
                  icon: const Icon(Icons.troubleshoot_outlined, size: 20),
                  label: const Text('Connection checks',
                      textAlign: TextAlign.center)),
            ]
          ]);
          final details = _ConnectionInformation(
            productLabel: productLabel,
            compact: tight,
            download: download,
            upload: upload,
            countersAvailable: countersAvailable,
            recordingNotice: recordingNotice,
            monthlyUsage: monthlyUsage,
            sessionLabel: sessionLabel,
            noHistory: noHistory,
            downRate: downRate,
            upRate: upRate,
          );
          final pane = ColoredBox(
            color: AppTheme.backgroundSecondary,
            child: Padding(
                padding: EdgeInsets.symmetric(vertical: wide ? 32 : 16),
                child: control),
          );
          final info = Center(
              child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: wide
                        ? width >= 1100
                            ? 48
                            : width < 800
                                ? 20
                                : 28
                        : padding,
                    vertical: wide ? 24 : 12),
                child: details),
          ));
          return Column(children: [
            header,
            const Divider(),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  if (testing) const TestNotice(),
                  Expanded(
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                  Expanded(
                                      flex: 46,
                                      child: ColoredBox(
                                          color: AppTheme.backgroundSecondary,
                                          child: _scrollable(pane))),
                                  const VerticalDivider(width: 1),
                                  Expanded(flex: 54, child: _scrollable(info)),
                                ])
                          : SingleChildScrollView(
                              child: Column(children: [
                              pane,
                              const Divider(),
                              info,
                            ]))),
                ])),
          ]);
        })),
      );

  Widget _scrollable(Widget content) => LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Center(child: content),
          )));
}

class _ConnectionInformation extends StatelessWidget {
  const _ConnectionInformation({
    required this.productLabel,
    required this.compact,
    required this.download,
    required this.upload,
    required this.countersAvailable,
    this.recordingNotice,
    this.monthlyUsage,
    required this.sessionLabel,
    required this.noHistory,
    this.downRate,
    this.upRate,
  });

  final String productLabel, download, upload, sessionLabel;
  final bool compact, countersAvailable, noHistory;
  final String? recordingNotice, downRate, upRate;
  final Widget? monthlyUsage;

  @override
  Widget build(BuildContext context) {
    final gap = compact ? 12.0 : 26.0;
    return Column(
      key: const ValueKey('connection-information'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          const Icon(Icons.language, size: 24, color: AppTheme.accentPrimary),
          const SizedBox(width: 12),
          Expanded(
              child: Semantics(
            label: 'Server label: $productLabel. SecureWave Network.',
            excludeSemantics: true,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(productLabel,
                  style:
                      AppTheme.type(compact ? 19 : 24, 600, 1.3, spacing: -.4)),
              if (productLabel != 'SecureWave Network')
                Text('SecureWave Network', style: AppTheme.smallBody),
            ]),
          )),
        ]),
        SizedBox(height: compact ? 8 : 18),
        Semantics(
            label: 'Protocol: WireGuard',
            excludeSemantics: true,
            child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text('Protocol', style: AppTheme.smallBody),
                  Text('WireGuard', style: AppTheme.fieldLabel)
                ])),
        SizedBox(height: gap),
        const Divider(),
        SizedBox(height: gap),
        if (noHistory) ...[
          Text('Session transfer', style: AppTheme.sectionTitle),
          const SizedBox(height: 8),
          Text('Download and upload totals will appear here after you connect.',
              style: AppTheme.smallBody),
        ] else
          TransferSummary(
              download: download,
              upload: upload,
              available: countersAvailable,
              label: sessionLabel,
              compact: compact,
              downRate: downRate,
              upRate: upRate),
        if (recordingNotice != null) ...[
          const SizedBox(height: 8),
          Text(recordingNotice!, style: AppTheme.caption),
        ],
        if (monthlyUsage != null) ...[
          SizedBox(height: gap),
          const Divider(),
          SizedBox(height: gap / 2),
          monthlyUsage!,
        ],
      ],
    );
  }
}

/// Animation/focus state only. No service operations or completion timers.
class _ConnectionControl extends StatefulWidget {
  const _ConnectionControl({
    required this.status,
    required this.action,
    required this.compact,
    required this.disabled,
    required this.onPressed,
    this.baseDiameter,
  });
  final VpnStatus status;
  final String action;
  final bool compact;
  final bool disabled;
  final VoidCallback onPressed;
  final double? baseDiameter;

  @override
  State<_ConnectionControl> createState() => _ConnectionControlState();
}

class _ConnectionControlState extends State<_ConnectionControl>
    with SingleTickerProviderStateMixin {
  late final _ring =
      AnimationController(vsync: this, duration: AppTheme.ringDuration);
  final _states = WidgetStatesController();
  bool _reduced = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _states.addListener(_updateFocus);
  }

  void _updateFocus() {
    final focused = _states.value.contains(WidgetState.focused);
    if (focused == _focused) return;
    void update() {
      if (mounted) setState(() => _focused = focused);
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => update());
    } else {
      update();
    }
  }

  bool get _transition =>
      widget.status == VpnStatus.connecting ||
      widget.status == VpnStatus.disconnecting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = AppTheme.reduceMotion(context);
    _syncRing();
  }

  @override
  void didUpdateWidget(covariant _ConnectionControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncRing();
  }

  void _syncRing() {
    if (_transition && !_reduced) {
      if (!_ring.isAnimating) _ring.repeat();
    } else {
      _ring.stop();
    }
  }

  @override
  void dispose() {
    _states.dispose();
    _ring.dispose();
    super.dispose();
  }

  Color get _hue => switch (widget.status) {
        VpnStatus.connected => AppTheme.connected,
        VpnStatus.error => AppTheme.error,
        VpnStatus.disconnecting => AppTheme.textSecondary,
        _ => AppTheme.accentPrimary,
      };

  Color _surface(Set<WidgetState> states) {
    if (widget.disabled && !_transition) return AppTheme.disabledBackground;
    if (widget.status == VpnStatus.error) {
      if (states.contains(WidgetState.pressed)) {
        return AppTheme.surfaceInteractive;
      }
      if (states.contains(WidgetState.hovered)) return AppTheme.surfaceElevated;
      return AppTheme.surfacePrimary;
    }
    if (widget.status == VpnStatus.disconnected) {
      if (states.contains(WidgetState.pressed)) return AppTheme.accentPressed;
      if (states.contains(WidgetState.hovered)) return AppTheme.accentHover;
      return AppTheme.accentPrimary;
    }
    var alpha = switch (widget.status) {
      VpnStatus.disconnected => 0.0,
      VpnStatus.disconnecting => .04,
      _ => .08,
    };
    if (states.contains(WidgetState.pressed)) {
      alpha = widget.status == VpnStatus.disconnected ? .12 : .16;
    } else if (states.contains(WidgetState.hovered)) {
      alpha = widget.status == VpnStatus.disconnected ? .08 : .12;
    }
    return AppTheme.stateSurface(_hue, alpha: alpha);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final scale = scaler.scale(16) / 16;
          final desktop = scale <= 1.5
              ? 180 + (scale - 1).clamp(0, .5) * 120
              : 240 + (scale - 1.5).clamp(0, .5) * 80;
          final desired = widget.baseDiameter == null
              ? desktop - (widget.compact ? 20 : 0)
              : widget.baseDiameter! + (desktop - 180);
          final diameter =
              math.min(desired, constraints.maxWidth - 12).toDouble();
          final ink = widget.disabled && !_transition
              ? AppTheme.disabledForeground
              : widget.status == VpnStatus.disconnected
                  ? AppTheme.onAccent
                  : _hue;
          final style = AppTheme.button.copyWith(color: ink);
          // Match native button content constraints without shrinking text.
          final painter = TextPainter(
              text: TextSpan(text: 'Disconnecting', style: style),
              textDirection: Directionality.of(context),
              textScaler: scaler)
            ..layout();
          final contentHeight =
              (diameter >= 180 ? 48 : 36) + 12 + painter.height;
          final fits =
              painter.width <= diameter - 40 && contentHeight <= diameter - 40;
          painter.dispose();
          final icon = _transition && _reduced
              ? Icons.hourglass_empty
              : widget.status == VpnStatus.error && widget.action == 'Try again'
                  ? Icons.refresh
                  : Icons.power_settings_new;
          final circle = SizedBox.square(
            dimension: diameter,
            child: Stack(alignment: Alignment.center, children: [
              SizedBox.expand(
                child: TextButton(
                  key: const ValueKey('connection-action'),
                  statesController: _states,
                  onPressed: widget.disabled ? null : widget.onPressed,
                  style: ButtonStyle(
                    shape: const WidgetStatePropertyAll(CircleBorder()),
                    minimumSize: const WidgetStatePropertyAll(Size.zero),
                    padding: const WidgetStatePropertyAll(EdgeInsets.all(20)),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    animationDuration:
                        _reduced ? Duration.zero : AppTheme.interactionDuration,
                    backgroundColor: WidgetStateProperty.resolveWith(_surface),
                    foregroundColor:
                        const WidgetStatePropertyAll(AppTheme.textPrimary),
                    side: WidgetStatePropertyAll(BorderSide(
                        width: 2,
                        color: widget.disabled && !_transition
                            ? AppTheme.borderStrong
                            : _hue)),
                  ),
                  child: Semantics(
                    label: widget.action,
                    excludeSemantics: true,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, size: diameter >= 180 ? 48 : 36, color: ink),
                      if (fits) ...[
                        const SizedBox(height: 12),
                        Text(widget.action,
                            textAlign: TextAlign.center, style: style),
                      ],
                    ]),
                  ),
                ),
              ),
              if (_transition && !_reduced)
                IgnorePointer(
                  child: ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: diameter - 16,
                      child: AnimatedBuilder(
                        animation: _ring,
                        builder: (context, child) =>
                            CustomPaint(painter: _BusyRing(_hue, _ring.value)),
                      ),
                    ),
                  ),
                ),
            ]),
          );
          return Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.backgroundSecondary,
                border: Border.all(
                    width: 2,
                    color: _focused
                        ? AppTheme.textPrimary
                        : _hue.withValues(alpha: .32)),
              ),
              child: circle,
            ),
            if (!fits) ...[
              const SizedBox(height: 8),
              ExcludeSemantics(
                  child: Text(widget.action,
                      textAlign: TextAlign.center, style: style)),
            ],
          ]);
        },
      );
}

class _BusyRing extends CustomPainter {
  _BusyRing(this.color, this.progress);
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = (Offset.zero & size).deflate(1);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawOval(bounds, paint..color = color.withValues(alpha: .16));
    canvas.drawArc(bounds, progress * math.pi * 2 - math.pi / 2, math.pi / 2,
        false, paint..color = color);
  }

  @override
  bool shouldRepaint(covariant _BusyRing oldDelegate) =>
      oldDelegate.color != color || oldDelegate.progress != progress;
}
