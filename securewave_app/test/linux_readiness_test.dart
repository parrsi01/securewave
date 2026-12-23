import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:securewave_app/app.dart';
import 'package:securewave_app/services/account_usage.dart';
import 'package:securewave_app/services/transfer_rate.dart';
import 'package:securewave_app/services/vpn_service.dart';
import 'package:securewave_app/ui/diagnostics.dart';
import 'package:securewave_app/ui/monthly_usage.dart';

import 'account_usage_test.dart' show UsageApi, summary;
import 'support/ui_fixtures.dart';

class _LockedStorage extends Fake implements FlutterSecureStorage {
  bool locked = true;
  @override
  Future<String?> read(
      {required String key,
      dynamic iOptions,
      dynamic aOptions,
      dynamic lOptions,
      dynamic webOptions,
      dynamic mOptions,
      dynamic wOptions}) async {
    if (locked) throw PlatformException(code: 'locked');
    return null;
  }
}

class _Api extends UsageApi {
  _Api() : super(summary());
  Completer<MonthlyAccountUsage>? pending;
  int calls = 0;
  bool testService = false;
  @override
  bool get isProduction => !testService;
  @override
  Future<bool> hasWireGuardServer() async => false;

  @override
  Future<void> checkSession() async {}
  @override
  Future<MonthlyAccountUsage> fetchMonthlyUsage(
      {List<int> sessionIds = const []}) {
    calls++;
    return pending?.future ?? super.fetchMonthlyUsage(sessionIds: sessionIds);
  }
}

class _Vpn extends VpnService {
  VpnStatus runtime = VpnStatus.disconnected;
  int disconnects = 0;
  int ipQueries = 0;
  @override
  Future<bool> refreshAvailability() async => true;
  @override
  Future<String> getPublicIp() async {
    ipQueries++;
    return '192.0.2.1';
  }

  @override
  Future<VpnStatus> refreshRuntimeStatus() async => runtime;
  @override
  Future<Map<Object?, Object?>> usageRecordingStatus() async =>
      {'owned': false};
  @override
  Future<VpnStatus> disconnect() async {
    disconnects++;
    return VpnStatus.disconnected;
  }
}

void main() {
  setUpAll(loadFixtureFonts);
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('a serverless demo stops before network probing and key creation',
      (tester) async {
    final api = _Api()..testService = true;
    api.data['last_session'] = null;
    FlutterSecureStorage.setMockInitialValues(
        {api.storageKey('access_token'): 'demo'});
    final vpn = _Vpn();
    await tester.pumpWidget(SecureWaveApp(api: api, vpn: vpn));
    await tester.pumpAndSettle();
    expect(find.textContaining('after you connect'), findsOneWidget);
    expect(find.text('Connection checks'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('connection-action')));
    await tester.pumpAndSettle();
    expect(find.textContaining('no WireGuard server'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(vpn.ipQueries, 0);
    expect(vpn.disconnects, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('healthy API and helper cannot mask a missing server on a retry',
      (tester) async {
    final server = Completer<bool>();
    var calls = 0;
    await tester.pumpWidget(fixtureHost(ConnectionChecks(
        api: () async => true,
        helper: () async => true,
        server: () async => ++calls == 1 ? await server.future : true)));
    await tester.pump();
    final retry = find.widgetWithText(TextButton, 'Run again');
    expect(tester.widget<TextButton>(retry).onPressed, isNull);
    server.complete(false);
    await tester.pumpAndSettle();
    expect(find.textContaining('No WireGuard server'), findsOneWidget);
    expect(find.text('Ready'), findsNWidgets(2));
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(find.text('Available for this account'), findsOneWidget);
    expect(find.textContaining('No WireGuard server'), findsNothing);
  });

  test('rates use elapsed time, omit first sample and reset on rollover', () {
    final rate = TransferRate();
    rate.sample(Duration.zero, 100, 80);
    expect(rate.up, isNull);
    rate.sample(const Duration(milliseconds: 1500), 400, 110);
    expect(rate.down, 200);
    expect(rate.up, 20);
    rate.sample(const Duration(seconds: 2), 0, 111);
    expect(rate.down, isNull);
    expect(rate.up, isNull);
    rate.reset();
    rate.sample(const Duration(seconds: 8), 30, 23);
    expect(rate.down, isNull);
  });

  testWidgets('locked keyring can be retried without a restart',
      (tester) async {
    final storage = _LockedStorage();
    await tester.pumpWidget(SecureWaveApp(storage: storage));
    await tester.pumpAndSettle();
    expect(find.text('Unlock your Linux keyring'), findsOneWidget);
    storage.locked = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsNWidgets(2));
  });

  testWidgets('password reveal resets when switching to sign-in',
      (tester) async {
    await tester.pumpWidget(const SecureWaveApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Show password'));
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText).at(1))
            .obscureText,
        isFalse);
    await tester.ensureVisible(find.text('Already have an account? Sign in'));
    await tester.tap(find.text('Already have an account? Sign in'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<EditableText>(find.byType(EditableText).last).obscureText,
        isTrue);
  });

  testWidgets('diagnostics prevent repeated checks and hide native errors',
      (tester) async {
    final pending = Completer<bool>();
    await tester.pumpWidget(fixtureHost(ConnectionChecks(
        api: () => pending.future,
        helper: () async => throw Exception('sensitive'))));
    await tester.pump();
    expect(find.textContaining('sensitive'), findsNothing);
    expect(find.textContaining('Sign out of Linux'), findsOneWidget);
    final button = find.widgetWithText(TextButton, 'Run again');
    expect(tester.widget<TextButton>(button).onPressed, isNull);
    pending.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
    expect(tester.widget<TextButton>(button).onPressed, isNotNull);
  });

  testWidgets(
      'manual and timer refreshes join one request and restore the action',
      (tester) async {
    final api = _Api();
    final store = AccountUsageStore(api);
    addTearDown(store.dispose);
    await store.initialize();
    await tester.pumpWidget(fixtureHost(Scaffold(
        body: ListenableBuilder(
            listenable: store,
            builder: (context, child) =>
                MonthlyUsageView(store: store, onRefresh: store.refresh)))));
    api.pending = Completer<MonthlyAccountUsage>();
    final first = store.refresh();
    expect(store.refresh(), same(first));
    expect(api.calls, 2);
    await tester.pump();
    expect(
        tester.widget<IconButton>(find.byType(IconButton)).onPressed, isNull);
    api.pending!.completeError(Exception('offline'));
    await first;
    await tester.pump();
    expect(tester.widget<IconButton>(find.byType(IconButton)).onPressed,
        isNotNull);
    expect(find.textContaining('Showing saved usage'), findsOneWidget);
  });

  testWidgets(
      'an unowned tunnel is never disconnected, even without a baseline',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'fixture'});
    final vpn = _Vpn()..runtime = VpnStatus.connected;
    await tester.pumpWidget(SecureWaveApp(api: _Api(), vpn: vpn));
    await tester.pumpAndSettle();
    expect(find.textContaining('another SecureWave window'), findsOneWidget);
    expect(vpn.disconnects, 0);
    vpn.runtime = VpnStatus.disconnected;
    await tester.tap(find.byKey(const ValueKey('connection-action')));
    await tester.pumpAndSettle();
    expect(find.text('Disconnected'), findsOneWidget);
    expect(vpn.disconnects, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('failed status probe does not report disconnection',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'fixture'});
    final vpn = _Vpn()..runtime = VpnStatus.error;
    await tester.pumpWidget(SecureWaveApp(api: _Api(), vpn: vpn));
    await tester.pumpAndSettle();
    expect(find.text('Connection error'), findsOneWidget);
    expect(find.text('Disconnected'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
