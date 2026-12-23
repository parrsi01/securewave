import 'dart:convert';
import 'dart:math';
import 'account_usage.dart';

import 'package:dio/dio.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  bool get unauthorized => statusCode == 401;

  @override
  String toString() => message;
}

class WireGuardConfigParameters {
  const WireGuardConfigParameters({
    required this.address,
    required this.dns,
    required this.serverPublicKey,
    required this.endpoint,
    required this.allowedIps,
    required this.keepalive,
    required this.location,
    this.deviceId,
    this.serverId,
  });

  final String address;
  final String? dns;
  final String serverPublicKey;
  final String endpoint;
  final String allowedIps;
  final int? keepalive;
  final String location;
  final int? deviceId;
  final String? serverId;

  factory WireGuardConfigParameters.fromJson(Map<String, dynamic> json) {
    final source = json['wireguard_config']?.toString() ?? '';
    if (source.trim().isEmpty) {
      throw const ApiException(
        'SecureWave returned an empty WireGuard config.',
      );
    }

    Map<String, String>? current;
    Map<String, String>? interface;
    Map<String, String>? peer;
    for (final rawLine in const LineSplitter().convert(source)) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      if (line == '[Interface]') {
        if (interface != null || peer != null) {
          throw const ApiException(
            'SecureWave returned an invalid WireGuard config.',
          );
        }
        current = interface = {};
        continue;
      }
      if (line == '[Peer]') {
        if (interface == null || peer != null) {
          throw const ApiException(
            'SecureWave returned an invalid WireGuard config.',
          );
        }
        current = peer = {};
        continue;
      }
      final separator = line.indexOf('=');
      if (current == null || separator < 1) {
        throw const ApiException(
          'SecureWave returned an invalid WireGuard config.',
        );
      }
      final key = line.substring(0, separator).trim().toLowerCase();
      final value = line.substring(separator + 1).trim();
      if (current.containsKey(key)) {
        throw const ApiException(
          'SecureWave returned an invalid WireGuard config.',
        );
      }
      if (current == interface && key == 'privatekey') {
        if (value.isNotEmpty) {
          throw const ApiException(
            'SecureWave returned a server-side private key; connection was stopped.',
          );
        }
        continue;
      }
      final allowed = current == interface
          ? const {'address', 'dns'}
          : const {
              'publickey',
              'endpoint',
              'allowedips',
              'persistentkeepalive',
            };
      if (!allowed.contains(key) || !_safeValue(value)) {
        throw const ApiException(
          'SecureWave returned unsupported WireGuard settings.',
        );
      }
      current[key] = value;
    }

    final address = interface?['address'];
    final serverPublicKey = peer?['publickey'];
    final endpoint = peer?['endpoint'];
    final allowedIps = peer?['allowedips'];
    if (address == null ||
        !_safeNetworkList(address) ||
        serverPublicKey == null ||
        !_safeKey(serverPublicKey) ||
        endpoint == null ||
        !_safeEndpoint(endpoint) ||
        allowedIps == null ||
        !_safeNetworkList(allowedIps)) {
      throw const ApiException(
        'SecureWave returned incomplete WireGuard settings.',
      );
    }
    final dns = interface?['dns'];
    if (dns != null && !_safeNetworkList(dns)) {
      throw const ApiException('SecureWave returned invalid DNS settings.');
    }
    final keepaliveText = peer?['persistentkeepalive'];
    final keepalive =
        keepaliveText == null ? null : int.tryParse(keepaliveText);
    if (keepaliveText != null &&
        (keepalive == null || keepalive < 0 || keepalive > 3600)) {
      throw const ApiException(
        'SecureWave returned invalid WireGuard settings.',
      );
    }
    final rawLocation = json['server_location']?.toString().trim();

    return WireGuardConfigParameters(
      deviceId: json['device_id'] is int ? json['device_id'] as int : null,
      serverId: json['server_id']?.toString(),
      address: address,
      dns: dns,
      serverPublicKey: serverPublicKey,
      endpoint: endpoint,
      allowedIps: allowedIps,
      keepalive: keepalive,
      location:
          rawLocation == null || rawLocation.isEmpty || !_safeValue(rawLocation)
              ? 'SecureWave Network'
              : rawLocation,
    );
  }

  String toClientConfig(String privateKey) {
    if (!_safeKey(privateKey)) {
      throw const ApiException('The local WireGuard key could not be used.');
    }
    return [
      '[Interface]',
      'PrivateKey = $privateKey',
      'Address = $address',
      if (dns != null) 'DNS = $dns',
      '',
      '[Peer]',
      'PublicKey = $serverPublicKey',
      'Endpoint = $endpoint',
      'AllowedIPs = $allowedIps',
      if (keepalive != null && keepalive! > 0)
        'PersistentKeepalive = $keepalive',
      '',
    ].join('\n');
  }

  static bool _safeValue(String value) =>
      value.isNotEmpty && !value.contains('\n') && !value.contains('\r');

  static bool _safeKey(String value) =>
      RegExp(r'^[A-Za-z0-9+/]{43}=$').hasMatch(value);

  static bool _safeNetworkList(String value) =>
      value.isNotEmpty && RegExp(r'^[0-9A-Fa-f:.,/\s]+$').hasMatch(value);

  static bool _safeEndpoint(String value) => RegExp(
        r'^(?:[A-Za-z0-9.-]+|\[[0-9A-Fa-f:.]+\]):[1-9][0-9]{0,4}$',
      ).hasMatch(value);
}

class ApiService {
  ApiService({Dio? dio, String? baseUrl})
      : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? apiBaseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 30),
                headers: {'Content-Type': 'application/json'},
                validateStatus: (_) => true,
              ),
            );

  static const productionUrl = 'https://api.securewaveapp.com/api';
  static const apiBaseUrl = String.fromEnvironment(
    'SECUREWAVE_API_BASE_URL',
    defaultValue: productionUrl,
  );

  final Dio _dio;
  String? _accessToken;

  bool get isProduction => _dio.options.baseUrl == productionUrl;

  // Preserve installed production credentials. A development API has its own
  // account IDs, sessions, usage records and WireGuard identity.
  String storageKey(String key) => isProduction
      ? key
      : 'dev_${base64Url.encode(utf8.encode(_dio.options.baseUrl))}_$key';

  void setAccessToken(String? token) => _accessToken = token;

  Future<String> login({required String email, required String password}) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<void> register({
    required String email,
    required String password,
  }) async {
    await _request(
      'POST',
      '/auth/register',
      body: {'email': email, 'password': password},
      authenticated: false,
    );
  }

  Future<String> _authenticate(String path, Map<String, dynamic> body) async {
    final data = await _request('POST', path, body: body, authenticated: false);
    final token = data['access_token']?.toString();
    if (token == null || token.isEmpty) {
      throw const ApiException('The API did not return a sign-in token.');
    }
    return token;
  }

  Future<bool> checkReadiness() async {
    final data = await _request('GET', '/ready', authenticated: false);
    return data['status'] == 'ready' && data['database'] == 'connected';
  }

  /// Queries eligibility for this account without provisioning a device.
  /// An unknown response must never be displayed as server availability.
  Future<bool> hasWireGuardServer() async {
    final data = await _request('GET', '/vpn/protocols',
        queryParameters: {'device_type': 'linux'});
    final protocols = data['protocols'];
    if (protocols is List) {
      for (final item in protocols) {
        if (item is Map && item['protocol'] == 'wireguard') {
          if (item['enabled'] is bool &&
              item['server_enabled'] is bool &&
              item['platform_supported'] is bool) {
            return item['enabled'] == true &&
                item['server_enabled'] == true &&
                item['platform_supported'] == true;
          }
        }
      }
    }
    throw const ApiException('Could not check WireGuard availability.');
  }

  Future<void> checkSession() async {
    await _request('GET', '/auth/me');
  }

  Future<MonthlyAccountUsage> fetchMonthlyUsage(
          {List<int> sessionIds = const []}) async =>
      MonthlyAccountUsage.fromJson(await _request('GET', '/vpn/usage/monthly',
          queryParameters:
              sessionIds.isEmpty ? null : {'session_ids': sessionIds}));

  Future<String> currentUserId() async {
    final data = await _request('GET', '/auth/me');
    final id = data['id'];
    if (id is num && id > 0) return id.toString();
    throw const ApiException('Could not identify the SecureWave account.');
  }

  Future<WireGuardConfigParameters> fetchWireGuardConfig({
    required String publicKey,
  }) async {
    final data = await _request(
      'POST',
      '/vpn/config',
      body: {'public_key': publicKey},
    );
    return WireGuardConfigParameters.fromJson(data);
  }

  Future<UsageSession> startUsage(WireGuardConfigParameters parameters) async {
    if (parameters.deviceId == null ||
        parameters.deviceId! <= 0 ||
        parameters.serverId == null ||
        parameters.serverId!.isEmpty) {
      throw const ApiException(
        'The server does not support persistent usage recording.',
      );
    }
    final random = Random.secure();
    final token = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final startKey = List.generate(
            16, (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'))
        .join();
    final body = {
      'device_id': parameters.deviceId,
      'server_id': parameters.serverId,
      'protocol': 'wireguard',
      'metering_version': 2,
      'idempotency_key': 'start:$startKey',
      'reporting_token': token,
    };
    for (var attempt = 0;; attempt++) {
      try {
        final data = await _request(
          'POST',
          '/vpn/usage/sessions/start',
          body: body,
        );
        final id = data['session_id'];
        if (id is! int ||
            id <= 0 ||
            data['metering_version'] != 2 ||
            data['disconnected_at'] != null) {
          throw const ApiException(
            'The server did not create a persistent usage session.',
          );
        }
        return UsageSession(id: id, token: token);
      } on ApiException catch (error) {
        if (error.statusCode != null || attempt >= 2) rethrow;
        await Future<void>.delayed(Duration(seconds: attempt + 1));
      }
    }
  }

  Future<void> finishFailedUsage(UsageSession session) => _request(
        'POST',
        '/vpn/usage/sessions/${session.id}/disconnect',
        body: {
          'idempotency_key': 'failed:${session.id}',
          'reason': 'connect_failed',
        },
      ).then((_) {});

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, dynamic>? queryParameters,
    bool authenticated = true,
  }) async {
    try {
      final response = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: queryParameters,
        options: Options(
          method: method,
          headers: {
            if (authenticated &&
                _accessToken != null &&
                _accessToken!.isNotEmpty)
              'Authorization': 'Bearer $_accessToken',
          },
        ),
      );
      final statusCode = response.statusCode ?? 0;
      if (statusCode < 200 || statusCode >= 300) {
        throw ApiException(
          _errorMessage(
            statusCode,
            method: method,
            path: path,
            responseData: response.data,
          ),
          statusCode: statusCode,
        );
      }
      final payload = response.data;
      if (payload is Map) {
        return Map<String, dynamic>.from(payload);
      }
      throw const ApiException(
          'SecureWave returned an unexpected response. Try again later.');
    } on DioException catch (error) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw const ApiException(
            'SecureWave took too long to respond. Try again.');
      }
      throw const ApiException(
        'Unable to reach SecureWave. Check your connection and try again.',
      );
    }
  }

  String _errorMessage(
    int statusCode, {
    required String method,
    required String path,
    required Object? responseData,
  }) {
    final registering =
        method.toUpperCase() == 'POST' && path == '/auth/register';
    if (statusCode == 401) {
      if (method.toUpperCase() == 'POST' && path == '/auth/login') {
        return 'Invalid email or password.';
      }
      if (registering) {
        return 'SecureWave could not authorize account creation. Please try again later.';
      }
      return 'Your session has expired. Sign in again.';
    }
    if (registering &&
        (statusCode == 409 ||
            (statusCode == 400 && _isDuplicateAccount(responseData)))) {
      return 'An account with this email already exists.';
    }
    if (statusCode == 400 || statusCode == 422) {
      if (path.startsWith('/vpn/')) {
        return 'SecureWave rejected the VPN request. Check for an app update.';
      }
      return 'Check the email and password fields and try again.';
    }
    if (statusCode == 429) {
      return 'Too many attempts. Wait a moment and try again.';
    }
    if (statusCode == 402 && path.startsWith('/vpn/')) {
      return 'Your 5 GB monthly allowance is used. It renews next month (UTC).';
    }
    if (path == '/vpn/config') {
      if (statusCode == 503) {
        final envelope = responseData is Map ? responseData['error'] : null;
        final detail = envelope is Map
            ? envelope['message']
            : responseData is Map
                ? responseData['detail']
                : null;
        if (detail == 'No WireGuard servers are available.') {
          return 'No VPN server is available. Try again later.';
        }
        return 'SecureWave could not set up WireGuard on the server. Try again later.';
      }
      if (statusCode == 403) {
        return 'Check your plan and device limit before connecting.';
      }
      if (statusCode == 409) {
        return 'This device could not be registered. Check your account or contact support.';
      }
    }
    if (statusCode >= 500) return 'SecureWave server error.';
    return 'SecureWave could not complete the request (HTTP $statusCode).';
  }

  bool _isDuplicateAccount(Object? responseData) {
    if (responseData is! Map) return false;
    final error = responseData['error'];
    final message = error is Map ? error['message'] : responseData['detail'];
    return message == 'Email already registered';
  }
}

class UsageSession {
  const UsageSession({required this.id, required this.token});
  final int id;
  final String token;
}
