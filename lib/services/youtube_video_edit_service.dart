import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// What the owner's posted video shows on YouTube, read with the owner's own
/// sign-in (`videos.list?part=snippet,status`).
///
/// `videos.update` replaces the whole `snippet` and `status` parts: a
/// writable property left out of the request is cleared on YouTube (its
/// tags, its category, its licence…). The parts read here are therefore
/// kept and sent back with only the settings the owner changed.
class YoutubeVideoSettings {
  YoutubeVideoSettings._(
    this._snippet,
    this._status, {
    required this.title,
    required this.description,
    required this.privacyStatus,
    required this.publishAt,
    required this.containsSyntheticMedia,
    required this.madeForKids,
    required this.thumbnailUrl,
  });

  factory YoutubeVideoSettings.fromJson(Map<String, Object?> video) {
    final snippet = video['snippet'];
    final status = video['status'];
    if (snippet is! Map || status is! Map) {
      throw const YoutubeVideoEditException(YoutubeVideoEditProblem.unexpected);
    }
    final privacy = status['privacyStatus'];
    if (privacy is! String ||
        !const {'public', 'unlisted', 'private'}.contains(privacy)) {
      throw const YoutubeVideoEditException(YoutubeVideoEditProblem.unexpected);
    }
    final publishAt = status['publishAt'] is String
        ? DateTime.tryParse(status['publishAt'] as String)
        : null;
    final thumbnails = snippet['thumbnails'];
    String? thumbnailUrl;
    if (thumbnails is Map) {
      for (final size in const ['maxres', 'standard', 'high', 'medium']) {
        final entry = thumbnails[size];
        if (entry is Map && entry['url'] is String) {
          thumbnailUrl = entry['url'] as String;
          break;
        }
      }
    }
    final declaredKids = status['selfDeclaredMadeForKids'];
    return YoutubeVideoSettings._(
      Map<String, Object?>.of(snippet.cast<String, Object?>()),
      Map<String, Object?>.of(status.cast<String, Object?>()),
      title: snippet['title'] is String ? snippet['title'] as String : '',
      description: snippet['description'] is String
          ? snippet['description'] as String
          : '',
      privacyStatus: privacy,
      publishAt: privacy == 'private' ? publishAt : null,
      containsSyntheticMedia: status['containsSyntheticMedia'] is bool
          ? status['containsSyntheticMedia'] as bool
          : null,
      madeForKids: declaredKids is bool
          ? declaredKids
          : status['madeForKids'] == true,
      thumbnailUrl: thumbnailUrl,
    );
  }

  final String title;
  final String description;

  /// `public`, `unlisted` or `private` (a scheduled video is private with
  /// [publishAt]).
  final String privacyStatus;
  final DateTime? publishAt;

  /// Null when the video was posted before YouTube asked about it.
  final bool? containsSyntheticMedia;
  final bool madeForKids;
  final String? thumbnailUrl;
  final Map<String, Object?> _snippet;
  final Map<String, Object?> _status;

  /// The visibility as the post screen names it: `scheduled` for a private
  /// video with a release time.
  String get visibility => privacyStatus == 'private' && publishAt != null
      ? 'scheduled'
      : privacyStatus;

  static const _writableSnippet = {
    'title',
    'description',
    'tags',
    'categoryId',
    'defaultLanguage',
    'defaultAudioLanguage',
  };
  static const _writableStatus = {
    'privacyStatus',
    'embeddable',
    'license',
    'publicStatsViewable',
    'selfDeclaredMadeForKids',
    'containsSyntheticMedia',
  };

  /// The `videos.update` body that keeps every writable property of the
  /// video and changes only the given settings. [visibility] is `public`,
  /// `unlisted`, `private` or `scheduled` (then [publishAt] is required).
  Map<String, Object?> updateBody({
    required String title,
    required String description,
    required String visibility,
    DateTime? publishAt,
    required bool? containsSyntheticMedia,
    required bool madeForKids,
  }) {
    final snippet = <String, Object?>{
      for (final entry in _snippet.entries)
        if (_writableSnippet.contains(entry.key)) entry.key: entry.value,
      'title': title,
      'description': description,
    };
    final status = <String, Object?>{
      for (final entry in _status.entries)
        if (_writableStatus.contains(entry.key)) entry.key: entry.value,
      'privacyStatus': visibility == 'scheduled' ? 'private' : visibility,
      'selfDeclaredMadeForKids': madeForKids,
      'containsSyntheticMedia': ?containsSyntheticMedia,
    };
    // A release time only goes with a scheduled video: leaving it out of
    // the request clears a schedule the owner turned off.
    if (visibility == 'scheduled') {
      if (publishAt == null) {
        throw ArgumentError.notNull('publishAt');
      }
      status['publishAt'] = publishAt.toUtc().toIso8601String();
    }
    return {'snippet': snippet, 'status': status};
  }
}

enum YoutubeVideoEditProblem {
  /// The signed-in account cannot see or change this video.
  notFound,

  /// Google did not give NIARIM permission to change videos.
  permission,

  /// YouTube refused a value (a release time in the past, a title with
  /// characters it does not allow…).
  rejected,

  /// The day's YouTube quota is used up.
  quota,

  /// YouTube could not be reached, or answered something else.
  unexpected,
}

class YoutubeVideoEditException implements Exception {
  const YoutubeVideoEditException(this.problem, {this.statusCode});

  final YoutubeVideoEditProblem problem;
  final int? statusCode;

  @override
  String toString() =>
      'YoutubeVideoEditException(${problem.name}'
      '${statusCode == null ? '' : ', $statusCode'})';
}

/// Changes the settings of the owner's posted video on YouTube with the
/// owner's own sign-in. The OAuth token never reaches the NIARIM API except
/// for the read-back the server makes once the change is done.
class YoutubeVideoEditService {
  YoutubeVideoEditService({
    http.Client? client,
    this.requestTimeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();

  final http.Client _client;

  /// Bound for the read and the update; without one a half-open
  /// connection leaves the settings screen waiting forever.
  final Duration requestTimeout;

  static final _videoId = RegExp(r'^[A-Za-z0-9_-]{11}$');

  Future<YoutubeVideoSettings> read({
    required String videoId,
    required String accessToken,
  }) async {
    _checkArguments(videoId, accessToken);
    final uri = Uri.https('www.googleapis.com', '/youtube/v3/videos', {
      'part': 'snippet,status',
      'id': videoId,
    });
    final response = await _client
        .get(uri, headers: {'Authorization': 'Bearer $accessToken'})
        .timeout(requestTimeout);
    final decoded = _decode(response);
    final items = decoded['items'];
    if (items is! List || items.isEmpty || items.first is! Map) {
      throw const YoutubeVideoEditException(YoutubeVideoEditProblem.notFound);
    }
    return YoutubeVideoSettings.fromJson(
      (items.first as Map).cast<String, Object?>(),
    );
  }

  Future<void> update({
    required String videoId,
    required String accessToken,
    required YoutubeVideoSettings original,
    required String title,
    required String description,
    required String visibility,
    DateTime? publishAt,
    required bool? containsSyntheticMedia,
    required bool madeForKids,
  }) async {
    _checkArguments(videoId, accessToken);
    final body = original.updateBody(
      title: title,
      description: description,
      visibility: visibility,
      publishAt: publishAt,
      containsSyntheticMedia: containsSyntheticMedia,
      madeForKids: madeForKids,
    );
    final uri = Uri.https('www.googleapis.com', '/youtube/v3/videos', {
      'part': 'snippet,status',
    });
    final response = await _client
        .put(
          uri,
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: jsonEncode({'id': videoId, ...body}),
        )
        .timeout(requestTimeout);
    _decode(response);
  }

  void _checkArguments(String videoId, String accessToken) {
    if (!_videoId.hasMatch(videoId)) {
      throw ArgumentError.value(videoId, 'videoId');
    }
    if (accessToken.isEmpty) {
      throw ArgumentError.value(accessToken, 'accessToken');
    }
  }

  Map<String, Object?> _decode(http.Response response) {
    Object? decoded;
    try {
      decoded = jsonDecode(
        utf8.decode(response.bodyBytes, allowMalformed: true),
      );
    } on FormatException {
      decoded = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is Map) return decoded.cast<String, Object?>();
      throw YoutubeVideoEditException(
        YoutubeVideoEditProblem.unexpected,
        statusCode: response.statusCode,
      );
    }
    throw YoutubeVideoEditException(
      _problemOf(response.statusCode, decoded),
      statusCode: response.statusCode,
    );
  }

  static YoutubeVideoEditProblem _problemOf(int statusCode, Object? body) {
    final reasons = <String>{};
    if (body is Map && body['error'] is Map) {
      final errors = (body['error'] as Map)['errors'];
      if (errors is List) {
        for (final error in errors) {
          if (error is Map && error['reason'] is String) {
            reasons.add(error['reason'] as String);
          }
        }
      }
    }
    if (reasons.contains('quotaExceeded') ||
        reasons.contains('dailyLimitExceeded') ||
        reasons.contains('rateLimitExceeded')) {
      return YoutubeVideoEditProblem.quota;
    }
    if (statusCode == 404 || reasons.contains('videoNotFound')) {
      return YoutubeVideoEditProblem.notFound;
    }
    if (statusCode == 401 ||
        reasons.contains('insufficientPermissions') ||
        reasons.contains('forbidden') ||
        (statusCode == 403 && reasons.isEmpty)) {
      return YoutubeVideoEditProblem.permission;
    }
    if (statusCode == 400) return YoutubeVideoEditProblem.rejected;
    return YoutubeVideoEditProblem.unexpected;
  }
}
