import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The hashed key of an account in a `GET /me/feed-changes` reply: the
/// first 16 hex digits of the SHA-256 of `user:{id}` (the server's
/// `feedUserKey`).
String feedUserKey(String userId) => _key('user:$userId');

/// The hashed key of a work in a `GET /me/feed-changes` reply (the server's
/// `feedWorkKey`).
String feedWorkKey(String workId) => _key('work:$workId');

String _key(String text) =>
    sha256.convert(utf8.encode(text)).toString().substring(0, 16);
