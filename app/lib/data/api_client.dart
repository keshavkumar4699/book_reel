import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'ai_client.dart' show bookreelApi;
import 'segments.dart' show deviceIdProvider;
import 'settings_provider.dart';

class ApiException implements Exception {
  ApiException(this.status, this.body);
  final int status;
  final String body;
  @override
  String toString() => 'API error $status: $body';

  /// The server's own explanation (e.g. "Links aren't allowed here."), if any.
  String? get message {
    try {
      final j = jsonDecode(body);
      return j is Map && j['message'] is String ? j['message'] as String : null;
    } catch (_) {
      return null;
    }
  }

  /// Too many requests: try again in a moment.
  bool get rateLimited => status == 429;
}

/// Client for the Cloro server's account, activity, social, sync and share
/// endpoints (server/src/app.ts). Callers are identified by device ID until
/// Google sign-in is configured (IMPLEMENTATION_PLAN.md Phase 7).
class BookReelApi {
  BookReelApi({required this.baseUrl, required this.deviceId, http.Client? httpClient, DateTime Function()? clock})
      : _http = httpClient ?? http.Client(),
        _clock = clock ?? DateTime.now;

  final String baseUrl;
  final String deviceId;
  final http.Client _http;
  final DateTime Function() _clock;

  bool get enabled => baseUrl.isNotEmpty;

  Map<String, String> get _headers => {
        'content-type': 'application/json',
        'x-device-id': deviceId,
        'x-tz-offset': '${_clock().timeZoneOffset.inMinutes}',
      };

  Future<dynamic> _send(String method, String path, [Object? body]) async {
    final uri = Uri.parse('$baseUrl$path');
    final req = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) req.body = jsonEncode(body);
    final res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    // JSON is always UTF-8; don't rely on the response declaring a charset.
    final text = utf8.decode(res.bodyBytes, allowMalformed: true);
    if (res.statusCode >= 400) throw ApiException(res.statusCode, text);
    return text.isEmpty ? null : jsonDecode(text);
  }

  Future<Map<String, dynamic>> me() async => (await _send('GET', '/v1/me')) as Map<String, dynamic>;

  /// This month's AI books: `{period, books_used, books_limit}`.
  Future<Map<String, dynamic>> aiUsage({required String tier}) async =>
      (await _send('GET', '/v1/me/ai-usage?tier=${Uri.encodeQueryComponent(tier)}')) as Map<String, dynamic>;

  /// Today's natural voice: `{available, day, chars_used, chars_limit}`.
  Future<Map<String, dynamic>> speechUsage({required String tier}) async =>
      (await _send('GET', '/v1/me/speech-usage?tier=${Uri.encodeQueryComponent(tier)}')) as Map<String, dynamic>;

  /// Has the server check a Play purchase; returns the account's plan.
  Future<Map<String, dynamic>> verifyPurchase({required String productId, required String purchaseToken}) async =>
      (await _send('POST', '/v1/billing/verify', {'product_id': productId, 'purchase_token': purchaseToken})) as Map<String, dynamic>;

  /// The plan the server has on record for this account.
  Future<Map<String, dynamic>> entitlement() async => (await _send('GET', '/v1/billing/entitlement')) as Map<String, dynamic>;

  /// Natural read-aloud audio (MP3) for [text]. Throws [ApiException] 503
  /// when the server has no voice provider, 429 over the daily allowance.
  Future<Uint8List> speech({required String text, required String voice, required double speed, required String tier}) async {
    final req = http.Request('POST', Uri.parse('$baseUrl/v1/tts'))
      ..headers.addAll(_headers)
      ..body = jsonEncode({'text': text, 'voice': voice, 'speed': speed, 'tier': tier});
    final res = await http.Response.fromStream(await _http.send(req).timeout(const Duration(seconds: 30)));
    if (res.statusCode >= 400) throw ApiException(res.statusCode, utf8.decode(res.bodyBytes, allowMalformed: true));
    return res.bodyBytes;
  }

  /// A crash report (Settings → Send crash reports): the error and where it
  /// happened, the app version and platform.
  Future<void> reportError({required String message, required String stack, required String version}) =>
      _send('POST', '/v1/errors', {'message': message, 'stack': stack, 'version': version, 'platform': 'android'});

  /// Everything the server keeps about you (GET /v1/me/export).
  Future<Map<String, dynamic>> exportData() async => (await _send('GET', '/v1/me/export')) as Map<String, dynamic>;

  /// Erases the account and everything tied to it on the server.
  Future<void> deleteAccount() => _send('DELETE', '/v1/me');

  /// Updates the server's copy of the profile. Throws [ApiException] 409
  /// when [handle] belongs to someone else.
  Future<void> updateProfile({
    String? displayName,
    int? dailyGoalCards,
    String? goalUnit,
    int? dailyGoalMinutes,
    int? freezesPerWeek,
    String? handle,
    String? pronouns,
    String? bio,
    String? avatar,
    List<String>? genres,
    String? reading,
  }) =>
      _send('PUT', '/v1/me/profile', {
        'display_name': ?displayName,
        'daily_goal_cards': ?dailyGoalCards,
        'goal_unit': ?goalUnit,
        'daily_goal_minutes': ?dailyGoalMinutes,
        'freezes_per_week': ?freezesPerWeek,
        'handle': ?handle,
        'pronouns': ?pronouns,
        'bio': ?bio,
        'avatar': ?avatar,
        'genres': ?genres,
        'reading': ?reading,
      });

  Future<Map<String, dynamic>> uploadActivity(List<Map<String, dynamic>> events) async =>
      (await _send('POST', '/v1/activity/batch', {'tz_offset_min': _clock().timeZoneOffset.inMinutes, 'events': events}))
          as Map<String, dynamic>;

  /// Each day's reading as the app counts it, and the totals it shows
  /// (server: PUT /v1/me/stats).
  Future<void> uploadStats({required List<Map<String, dynamic>> days, Map<String, dynamic>? totals}) =>
      _send('PUT', '/v1/me/stats', {'days': days, 'totals': ?totals});

  Future<void> bookFinished(String title) => _send('POST', '/v1/activity/book-finished', {'title': title});

  Future<Map<String, dynamic>?> league() async {
    try {
      return (await _send('GET', '/v1/leagues/current')) as Map<String, dynamic>;
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> friendsBoard() async =>
      (((await _send('GET', '/v1/leaderboards/friends')) as Map<String, dynamic>)['rows'] as List).cast<Map<String, dynamic>>();

  /// The Journal feed, newest first, 20 at a time; [before] (an activity's
  /// `at`) loads the next page.
  Future<List<Map<String, dynamic>>> feed({String? before}) async => (((await _send(
              'GET', before == null ? '/v1/feed' : '/v1/feed?before=${Uri.encodeQueryComponent(before)}')) as Map<String, dynamic>)['items']
          as List)
      .cast<Map<String, dynamic>>();

  /// A reading session (see ReadingSession.toUpload); re-sending updates it.
  Future<void> postSession(Map<String, dynamic> session) => _send('POST', '/v1/activities/session', session);

  Future<List<Map<String, dynamic>>> comments(String activityId) async =>
      (((await _send('GET', '/v1/activities/${Uri.encodeComponent(activityId)}/comments')) as Map<String, dynamic>)['items'] as List)
          .cast<Map<String, dynamic>>();

  Future<Map<String, dynamic>> addComment(String activityId, String text) async =>
      ((await _send('POST', '/v1/activities/${Uri.encodeComponent(activityId)}/comments', {'text': text})) as Map<String, dynamic>)['comment']
          as Map<String, dynamic>;

  Future<void> deleteComment(String commentId) => _send('DELETE', '/v1/comments/${Uri.encodeComponent(commentId)}');

  Future<void> kudos(String activityId) => _send('POST', '/v1/activities/$activityId/kudos');

  /// Follows by invite code (an invite is personal: you then follow each
  /// other); returns their name, or null for an unknown code.
  Future<String?> addFriend(String code) async {
    try {
      final res = (await _send('POST', '/v1/social/follow-code', {'code': code})) as Map<String, dynamic>;
      return (res['friend'] as Map<String, dynamic>)['name'] as String;
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Blocks a reader: you stop following each other and neither can find,
  /// follow or comment on the other.
  Future<void> block(String userId) => _send('POST', '/v1/social/block/${Uri.encodeComponent(userId)}');

  Future<void> unblock(String userId) => _send('DELETE', '/v1/social/block/${Uri.encodeComponent(userId)}');

  Future<List<Map<String, dynamic>>> blocked() async =>
      (((await _send('GET', '/v1/social/blocked')) as Map<String, dynamic>)['items'] as List).cast<Map<String, dynamic>>();

  /// Reports a reader, an activity or a comment ([type]: user, activity, comment).
  /// Settings → Send feedback: an idea, a problem or anything else.
  Future<void> sendFeedback({
    required String kind,
    required String message,
    String contact = '',
    String version = '',
    String platform = '',
    String locale = '',
    String device = '',
  }) =>
      _send('POST', '/v1/feedback', {
        'kind': kind,
        'message': message,
        'contact': contact,
        'version': version,
        'platform': platform,
        'locale': locale,
        'device': device,
      });

  Future<void> report({required String type, required String id, required String reason, String note = ''}) =>
      _send('POST', '/v1/reports', {'type': type, 'id': id, 'reason': reason, 'note': note});

  /// Follows a reader (one way).
  Future<void> follow(String userId) => _send('POST', '/v1/social/follow/${Uri.encodeComponent(userId)}');

  Future<void> unfollow(String userId) => _send('DELETE', '/v1/social/follow/${Uri.encodeComponent(userId)}');

  /// Follows the reader with this @username; returns them, or null when no one has it.
  Future<Map<String, dynamic>?> followHandle(String handle) async {
    try {
      final res = (await _send('POST', '/v1/social/follow-handle', {'handle': handle})) as Map<String, dynamic>;
      return res['user'] as Map<String, dynamic>;
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 400) return null;
      rethrow;
    }
  }

  /// A reader's public profile: "me", a user id, or "@handle". Null when not found.
  Future<Map<String, dynamic>?> profile(String idOrHandle) async {
    try {
      return (await _send('GET', '/v1/users/${Uri.encodeComponent(idOrHandle)}')) as Map<String, dynamic>;
    } on ApiException catch (e) {
      if (e.status == 404) return null;
      rethrow;
    }
  }

  /// Who follows a reader ("me", a user id or "@handle").
  Future<List<Map<String, dynamic>>> followers(String idOrHandle) => _people(idOrHandle, 'followers');

  /// Whom a reader follows.
  Future<List<Map<String, dynamic>>> following(String idOrHandle) => _people(idOrHandle, 'following');

  Future<List<Map<String, dynamic>>> _people(String id, String which) async =>
      (((await _send('GET', '/v1/users/${Uri.encodeComponent(id)}/$which')) as Map<String, dynamic>)['items'] as List)
          .cast<Map<String, dynamic>>();

  Future<Map<String, dynamic>> pushSync(List<Map<String, dynamic>> items) async =>
      (await _send('PUT', '/v1/sync', {'items': items})) as Map<String, dynamic>;

  Future<Map<String, dynamic>> pullSync(int since) async => (await _send('GET', '/v1/sync?since=$since')) as Map<String, dynamic>;

  /// Asks the AI which typographic voice fits a book (paid tiers); returns
  /// the voice name. Only metadata and a short opening sample are sent.
  Future<String> bookProfile(
    String tier, {
    required String title,
    required String author,
    required String contentHash,
    List<String> subjects = const [],
    required String sample,
  }) async {
    final res = (await _send('POST', '/v1/book/profile', {
      'tier': tier,
      'book': {'title': title, 'author': author, 'content_hash': contentHash},
      'subjects': subjects.take(12).toList(),
      'sample': sample.length > 6000 ? sample.substring(0, 6000) : sample,
    })) as Map<String, dynamic>;
    return res['voice'] as String;
  }

  /// Creates a short share link with a web preview; returns its URL.
  Future<String> createShare(Map<String, dynamic> payload) async =>
      ((await _send('POST', '/v1/share', payload)) as Map<String, dynamic>)['url'] as String;
}

/// The server, while online features are on (Settings → Comfort & privacy).
final apiProvider = Provider<BookReelApi>((ref) => BookReelApi(
      baseUrl: ref.watch(settingsProvider.select((s) => s.online)) ? bookreelApi : '',
      deviceId: ref.watch(deviceIdProvider),
    ));
