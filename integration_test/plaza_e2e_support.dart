// Test-only plumbing for the Work Plaza end-to-end run on the Linux desktop
// against the local backend (backend/test/e2e/serve.ts). Nothing here is part
// of the app: the app's own code talks to the real API URL it was built
// with, and only these test hooks decide where the bytes go.
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

/// Hosts the app reaches directly (YouTube upload, thumbnails, avatars). The
/// test proxy answers for them with the local fake; nothing reaches Google.
const plazaGoogleHosts = {
  'www.googleapis.com',
  'youtube.googleapis.com',
  'i.ytimg.com',
  'yt3.ggpht.com',
};

/// The local backend's ports and test CA (written by serve.ts).
class LocalPlazaInfo {
  LocalPlazaInfo(this.directory, Map<String, dynamic> json)
    : httpsUrl = json['httpsUrl'] as String,
      apiUrl = json['apiUrl'] as String,
      controlUrl = json['controlUrl'] as String,
      proxy = json['proxy'] as String,
      caPem = File(json['ca'] as String).readAsStringSync();

  static LocalPlazaInfo? load(String directory) {
    if (directory.isEmpty) return null;
    final file = File('$directory/plaza.json');
    if (!file.existsSync()) return null;
    return LocalPlazaInfo(
      directory,
      jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
    );
  }

  final String directory;
  final String httpsUrl;
  final String apiUrl;
  final String controlUrl;
  final String proxy;
  final String caPem;
}

/// Trusts only the test CA; sends the Google hosts through the test proxy
/// and everything else direct (so no request can leave this machine).
class LocalPlazaHttpOverrides extends HttpOverrides {
  LocalPlazaHttpOverrides(this.info);

  final LocalPlazaInfo info;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final trusted = SecurityContext(withTrustedRoots: false)
      ..setTrustedCertificatesBytes(utf8.encode(info.caPem));
    final client = super.createHttpClient(trusted);
    client.findProxy = (uri) =>
        plazaGoogleHosts.contains(uri.host) ? 'PROXY ${info.proxy}' : 'DIRECT';
    return client;
  }
}

/// Talks to the local backend directly (as other people, and the controls).
class LocalPlazaClient {
  LocalPlazaClient(this.info);

  final LocalPlazaInfo info;
  final HttpClient _http = HttpClient()..findProxy = (_) => 'DIRECT';

  Future<Map<String, dynamic>> control(
    String path, [
    Map<String, Object?>? body,
  ]) async {
    final request = await _http.openUrl(
      body == null ? 'GET' : 'POST',
      Uri.parse('${info.controlUrl}$path'),
    );
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    final decoded = text.isEmpty ? null : jsonDecode(text);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'list': decoded};
  }

  Future<String> idToken(String sub, String email) async =>
      (await control('/__local/id-token', {
            'sub': sub,
            'email': email,
            'emailVerified': true,
          }))['idToken']
          as String;

  Future<({int status, dynamic json})> api(
    String method,
    String path, {
    String? sub,
    String? email,
    Object? body,
  }) async {
    final request = await _http.openUrl(
      method,
      Uri.parse('${info.apiUrl}$path'),
    );
    if (sub != null) {
      request.headers.set(
        'authorization',
        'Bearer ${await idToken(sub, email ?? '$sub@example.test')}',
      );
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    return (
      status: response.statusCode,
      json: text.isEmpty ? null : jsonDecode(text),
    );
  }

  /// Another person posts a work the way the app would (reserve, upload, register).
  Future<({String userId, String workId})> postAs(
    String sub, {
    required String title,
    required String channelId,
    bool isShort = false,
    List<String> tags = const [],
  }) async {
    final token = 'ya29.local-$sub';
    await control('/__local/youtube/channel', {
      'accessToken': token,
      'channelId': channelId,
      'title': '$sub channel',
    });
    final me = await api('GET', '/me/works', sub: sub);
    final reservation = await api(
      'POST',
      '/me/post-reservations',
      sub: sub,
      body: {'requestId': 'seed-$sub-${title.hashCode.abs()}'},
    );
    final video = await control('/__local/youtube/video', {
      'id': _videoId(title),
      'channelId': channelId,
      'title': title,
      'privacyStatus': 'unlisted',
    });
    final created = await api(
      'POST',
      '/works',
      sub: sub,
      body: {
        'youtubeVideoId': video['id'],
        'youtubeAccessToken': token,
        'reservationId': (reservation.json as Map)['reservationId'],
        'title': title,
        'description': '$title の説明',
        'isShort': isShort,
      },
    );
    if (created.status != 201) {
      throw StateError('seed post failed: ${created.status} ${created.json}');
    }
    final workId = video['id'] as String;
    for (final tag in tags) {
      await api(
        'PATCH',
        '/works/$workId/tags',
        sub: sub,
        body: {'action': 'add', 'tag': tag},
      );
    }
    return (userId: (me.json as Map)['authorId'] as String, workId: workId);
  }

  static String _videoId(String title) {
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
    var seed = title.hashCode ^ DateTime.now().microsecondsSinceEpoch;
    final out = StringBuffer();
    for (var i = 0; i < 11; i++) {
      out.write(alphabet[seed & 63]);
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    }
    return out.toString();
  }

  /// The local table's name (for raw reads through the control endpoint).
  Future<String> tableName() async {
    final file = File('${info.directory}/plaza.json');
    return (jsonDecode(file.readAsStringSync()) as Map)['table'] as String;
  }

  void close() => _http.close(force: true);
}

/// A GoogleSignIn platform that signs in as one test account with ID tokens
/// signed by the local backend's test key. Only the integration test installs it.
class LocalGoogleSignIn extends GoogleSignInPlatform {
  LocalGoogleSignIn(this.client, {required this.sub, required this.email});

  final LocalPlazaClient client;
  final String sub;
  final String email;
  bool signedIn = false;
  String get youtubeToken => 'ya29.local-$sub';

  Future<AuthenticationResults> _results() async => AuthenticationResults(
    user: GoogleSignInUserData(email: email, id: sub, displayName: 'E2E User'),
    authenticationTokens: AuthenticationTokenData(
      idToken: await client.idToken(sub, email),
    ),
  );

  @override
  Future<void> init(InitParameters params) async {}

  @override
  Future<AuthenticationResults?>? attemptLightweightAuthentication(
    AttemptLightweightAuthenticationParameters params,
  ) async => signedIn ? _results() : null;

  @override
  bool supportsAuthenticate() => true;

  @override
  Future<AuthenticationResults> authenticate(
    AuthenticateParameters params,
  ) async {
    signedIn = true;
    return _results();
  }

  @override
  bool authorizationRequiresUserInteraction() => false;

  @override
  Future<ClientAuthorizationTokenData?> clientAuthorizationTokensForScopes(
    ClientAuthorizationTokensForScopesParameters params,
  ) async => ClientAuthorizationTokenData(accessToken: youtubeToken);

  @override
  Future<ServerAuthorizationTokenData?> serverAuthorizationTokensForScopes(
    ServerAuthorizationTokensForScopesParameters params,
  ) async => null;

  @override
  Future<void> clearAuthorizationToken(
    ClearAuthorizationTokenParams params,
  ) async {}

  @override
  Future<void> signOut(SignOutParams params) async => signedIn = false;

  @override
  Future<void> disconnect(DisconnectParams params) async => signedIn = false;
}

/// Returns the one video file the test prepared, whatever the dialog asks.
class OneFilePicker extends FilePicker {
  OneFilePicker(this.path);

  final String path;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    @Deprecated('unused') bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(
      path: path,
      name: path.split('/').last,
      size: File(path).lengthSync(),
    ),
  ]);
}
