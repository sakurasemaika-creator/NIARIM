import 'dart:io';

import 'package:crypto/crypto.dart';

const _voiceFileName = 'niarim_fixed_voice.voice.gguf';

Future<void> main(List<String> arguments) async {
  if (arguments.length != 1) {
    stderr.writeln(
      'Usage: dart run tool/prepare_irodori_release_profile.dart <voice-profile.gguf>',
    );
    exitCode = 64;
    return;
  }
  if (!File('pubspec.yaml').existsSync() ||
      !Directory('android').existsSync()) {
    stderr.writeln('Run this command from the NIARIM repository root.');
    exitCode = 64;
    return;
  }

  final source = File(arguments.single);
  if (!await source.exists() || await source.length() <= 4) {
    stderr.writeln('The source voice profile does not exist or is empty.');
    exitCode = 66;
    return;
  }
  final header = await source.openRead(0, 4).expand((chunk) => chunk).toList();
  if (header.length != 4 || String.fromCharCodes(header) != 'GGUF') {
    stderr.writeln('The source file is not a valid GGUF voice profile.');
    exitCode = 65;
    return;
  }

  final destination = File('android/app/src/main/assets/tts/$_voiceFileName');
  await destination.parent.create(recursive: true);
  if (await source.resolveSymbolicLinks() == destination.absolute.path) {
    stderr.writeln('The source is already at the destination.');
    exitCode = 64;
    return;
  }

  await source.copy(destination.path);
  if (await source.length() != await destination.length()) {
    await destination.delete();
    stderr.writeln('Copied profile size does not match the source.');
    exitCode = 74;
    return;
  }
  final digest = await sha256.bind(destination.openRead()).first;
  stdout.writeln(
    'Installed private Irodori voice profile: ${destination.path}',
  );
  stdout.writeln('Bytes: ${await destination.length()}');
  stdout.writeln('SHA-256: $digest');
  stdout.writeln(
    'The file is ignored by Git and bundled only into local release builds.',
  );
}
