import 'dart:async';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

/// Structured error raised by the VOX LIVE Cloudflare Worker Room API.
/// Matches the canonical 21 Spark-migration error codes without exposing
/// credentials, stack traces, or paid-upgrade prompts.
class RoomBackendException implements Exception {
  final String code;
  final String message;
  final int? httpStatus;
  final Map<String, dynamic>? details;

  const RoomBackendException({
    required this.code,
    required this.message,
    this.httpStatus,
    this.details,
  });

  bool get isQuotaExceeded => code == 'FREE_QUOTA_EXCEEDED';

  bool get isAuthDenied =>
      code == 'UNAUTHENTICATED' ||
      code == 'ACCOUNT_DISABLED' ||
      code == 'ACCOUNT_BANNED' ||
      code == 'ACCOUNT_SUSPENDED';

  bool get isRoomTerminated =>
      code == 'ROOM_NOT_FOUND' ||
      code == 'ROOM_ALREADY_CLOSED' ||
      code == 'ROOM_NOT_JOINABLE';

  bool get isAccessDenied =>
      isAuthDenied ||
      code == 'ROOM_PRIVATE' ||
      code == 'ROOM_VIP_REQUIRED' ||
      code == 'ROOM_LOCKED' ||
      code == 'USER_KICKED' ||
      code == 'PUBLISH_NOT_ALLOWED' ||
      code == 'PERMISSION_DENIED';

  String get userFriendlyMessage {
    switch (code) {
      case 'FREE_QUOTA_EXCEEDED':
        return 'Live room service reached its free daily capacity limit. Please try again later.';
      case 'LIVEKIT_NOT_CONFIGURED':
        return 'Voice stage server credentials are not configured yet. Audio connection is unavailable.';
      case 'LIVEKIT_CONNECTION_FAILED':
        return message.isNotEmpty
            ? message
            : 'Unable to reach the LiveKit audio server. Please try again shortly.';
      case 'FIRESTORE_UNAVAILABLE':
        return 'Room database is temporarily unavailable. Please try again in a moment.';
      case 'UNAUTHENTICATED':
        return message.isNotEmpty
            ? message
            : 'Your session expired. Please sign in again.';
      case 'ACCOUNT_DISABLED':
      case 'ACCOUNT_BANNED':
      case 'ACCOUNT_SUSPENDED':
      case 'ROOM_NOT_FOUND':
      case 'ROOM_ALREADY_CLOSED':
      case 'ROOM_NOT_JOINABLE':
      case 'ROOM_PRIVATE':
      case 'ROOM_VIP_REQUIRED':
      case 'ROOM_LOCKED':
      case 'USER_KICKED':
      case 'SEAT_OCCUPIED':
      case 'SEAT_LOCKED':
      case 'SEAT_INVALID':
      case 'SEAT_NOT_OWNED':
      case 'PUBLISH_NOT_ALLOWED':
      case 'NOT_FOUND':
      case 'ALREADY_EXISTS':
      case 'FAILED_PRECONDITION':
      case 'INSUFFICIENT_BALANCE':
      case 'PAYMENT_VERIFICATION_FAILED':
      case 'PERMISSION_DENIED':
      case 'INVALID_ARGUMENT':
        return message;
      case 'RATE_LIMITED':
        return message.isNotEmpty
            ? message
            : 'Too many requests in a short window. Please try again later.';
      case 'BILLING_NOT_CONFIGURED':
        return message.isNotEmpty
            ? message
            : 'In-app billing verification is not configured on the server.';
      default:
        return message.isNotEmpty ? message : 'Request failed ($code).';
    }
  }

  @override
  String toString() => userFriendlyMessage;
}

/// Typed HTTP client for the VOX LIVE Cloudflare Worker Live Room API.
/// Authenticates every request with the active Firebase Auth ID token, retries
/// once with a forced token refresh on HTTP 401 (`UNAUTHENTICATED`), applies a
/// bounded timeout, and never logs tokens or Authorization headers.
class RoomBackendApi {
  RoomBackendApi({
    FirebaseAuth? auth,
    http.Client? httpClient,
    String? baseUrlOverride,
    Duration? timeout,
  })  : _auth = auth,
        _httpClient = httpClient ?? http.Client(),
        _baseUrlOverride = baseUrlOverride,
        _timeout = timeout ?? VoxAppConfig.roomApiTimeout;

  final FirebaseAuth? _auth;
  final http.Client _httpClient;
  final String? _baseUrlOverride;
  final Duration _timeout;

  FirebaseAuth get _resolvedAuth => _auth ?? FirebaseAuth.instance;

  String get _effectiveBaseUrl {
    final override = _baseUrlOverride?.trim() ?? '';
    if (override.isNotEmpty) {
      return override.replaceFirst(RegExp(r'/+$'), '');
    }
    return VoxAppConfig.normalizedRoomApiBaseUrl;
  }

  Uri _buildUri(String path, [Map<String, String>? queryParams]) {
    final base = _effectiveBaseUrl;
    if (!VoxAppConfig.isValidRoomApiBaseUrl(base)) {
      throw const RoomBackendException(
        code: 'INTERNAL_ERROR',
        message:
            'Live Room Worker API URL (VOX_ROOM_API_BASE_URL) is not configured.',
      );
    }

    final cleanPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$cleanPath');
    if (queryParams != null && queryParams.isNotEmpty) {
      return uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body,
  ) {
    return _sendWithTokenRetry(
      method: 'POST',
      path: path,
      body: body,
    );
  }

  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? queryParams,
  }) {
    return _sendWithTokenRetry(
      method: 'GET',
      path: path,
      queryParams: queryParams,
    );
  }

  Future<Map<String, dynamic>> _sendWithTokenRetry({
    required String method,
    required String path,
    Map<String, dynamic>? body,
    Map<String, String>? queryParams,
  }) async {
    final uri = _buildUri(path, queryParams);
    final user = _resolvedAuth.currentUser;
    if (user == null) {
      throw const RoomBackendException(
        code: 'UNAUTHENTICATED',
        message: 'User session is not authenticated.',
        httpStatus: 401,
      );
    }

    String? idToken = await user.getIdToken();
    if (idToken == null || idToken.trim().isEmpty) {
      throw const RoomBackendException(
        code: 'UNAUTHENTICATED',
        message: 'Unable to retrieve Firebase ID token.',
        httpStatus: 401,
      );
    }

    final firstAttempt = await _executeHttp(
      method: method,
      uri: uri,
      idToken: idToken.trim(),
      body: body,
    );

    if (firstAttempt.statusCode == 401) {
      // Force-refresh token once when Worker reports expired/stale token
      final refreshed = await user.getIdToken(true);
      if (refreshed != null && refreshed.trim().isNotEmpty) {
        final retryAttempt = await _executeHttp(
          method: method,
          uri: uri,
          idToken: refreshed.trim(),
          body: body,
        );
        return _decodeResponse(retryAttempt);
      }
    }

    return _decodeResponse(firstAttempt);
  }

  Future<http.Response> _executeHttp({
    required String method,
    required Uri uri,
    required String idToken,
    Map<String, dynamic>? body,
  }) async {
    final headers = <String, String>{
      'Authorization': 'Bearer $idToken',
      'Accept': 'application/json',
      if (method == 'POST') 'Content-Type': 'application/json',
    };

    try {
      if (method == 'GET') {
        return await _httpClient.get(uri, headers: headers).timeout(_timeout);
      }
      final encoded = jsonEncode(body ?? const <String, dynamic>{});
      return await _httpClient
          .post(uri, headers: headers, body: encoded)
          .timeout(_timeout);
    } on TimeoutException {
      throw const RoomBackendException(
        code: 'FIRESTORE_UNAVAILABLE',
        message:
            'Live room server request timed out. Please check your connection and try again.',
        httpStatus: 504,
      );
    } catch (e) {
      if (e is RoomBackendException) rethrow;
      throw const RoomBackendException(
        code: 'FIRESTORE_UNAVAILABLE',
        message:
            'Unable to connect to the Live Room server. Please verify network connectivity.',
        httpStatus: 503,
      );
    }
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic>? jsonMap;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        jsonMap = decoded;
      } else if (decoded is Map) {
        jsonMap = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      jsonMap = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (jsonMap != null) {
        if (jsonMap['success'] == false && jsonMap['error'] is Map) {
          throw _exceptionFromPayload(jsonMap, response.statusCode);
        }
        return jsonMap;
      }
      return const <String, dynamic>{'success': true};
    }

    if (jsonMap != null && jsonMap['error'] is Map) {
      throw _exceptionFromPayload(jsonMap, response.statusCode);
    }

    if (response.statusCode == 429) {
      throw const RoomBackendException(
        code: 'FREE_QUOTA_EXCEEDED',
        message:
            'Free-tier quota temporarily exceeded. Please try again later.',
        httpStatus: 429,
      );
    }

    throw RoomBackendException(
      code: response.statusCode == 401
          ? 'UNAUTHENTICATED'
          : response.statusCode == 503
              ? 'FIRESTORE_UNAVAILABLE'
              : 'INTERNAL_ERROR',
      message: 'Live room request failed (HTTP ${response.statusCode}).',
      httpStatus: response.statusCode,
    );
  }

  RoomBackendException _exceptionFromPayload(
    Map<String, dynamic> payload,
    int statusCode,
  ) {
    final errObj = payload['error'] is Map
        ? Map<String, dynamic>.from(payload['error'] as Map)
        : const <String, dynamic>{};
    final code = (errObj['code'] ?? 'INTERNAL_ERROR').toString().trim();
    final msg = (errObj['message'] ?? 'Request failed.').toString().trim();
    final details = errObj['details'] is Map
        ? Map<String, dynamic>.from(errObj['details'] as Map)
        : null;
    return RoomBackendException(
      code: code.isEmpty ? 'INTERNAL_ERROR' : code,
      message: msg,
      httpStatus: statusCode,
      details: details,
    );
  }
}
