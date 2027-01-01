// SPDX-License-Identifier: MIT
// spezado on this device, for the desktop app: downloaded once from its release, checked against the SHA-256 pinned
// in the app, unpacked into the app's support directory, and started – with its icon in the menu bar where it has
// one (`spezado tray`), else as the server alone (`spezado serve`). It runs on its own: closing the app leaves it
// running, and it can start at login.

import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'release.g.dart';

class Installer {
  Installer({
    this.binaryOverride,
    this.directory,
    this.port = 8048,
    this.patience = const Duration(seconds: 60),
    this.prompt = const Duration(seconds: 4),
  });

  /// A spezado program to use instead of downloading one – for tests and development.
  final String? binaryOverride;

  /// The workspace directory spezado works in; its default when null.
  final String? directory;

  /// Where spezado listens when the app starts it.
  final int port;

  /// How long a download may bring nothing before it counts as broken off, and spezado may take to answer once started.
  final Duration patience;

  /// How long spezado usually takes to answer at most. Later than that it waits for something: on macOS most likely
  /// for the person to answer whether it may have its key.
  final Duration prompt;

  /// The address spezado answers at when the app starts it.
  Uri get address => Uri.parse('http://127.0.0.1:$port');

  List<String> get _directory => [
    if (directory case final directory?) ...['--dir', directory],
  ];

  /// The platform as the pinned archives name it; null where spezado has no release.
  static String? get platform => switch (Abi.current()) {
    Abi.macosArm64 => 'macos-arm64',
    Abi.windowsX64 => 'windows-x64',
    Abi.linuxX64 => 'linux-x64',
    Abi.linuxArm64 => 'linux-arm64',
    _ => null,
  };

  /// Whether this device can have spezado installed by the app.
  bool get supported => binaryOverride != null || spezadoArchives.containsKey(platform);

  /// The version the app installs.
  String get version => binaryOverride == null ? spezadoVersion : 'local';

  /// Whether this build of spezado has an icon in the menu bar; the Linux releases have none.
  static bool get hasTray => !Platform.isLinux;

  Future<Directory> _home() async => Directory('${(await getApplicationSupportDirectory()).path}/spezado/$version');

  /// The program, if installed.
  Future<File?> binary() async {
    if (binaryOverride case final path?) return File(path);
    final file = File('${(await _home()).path}/spezado${Platform.isWindows ? '.exe' : ''}');
    return await file.exists() ? file : null;
  }

  /// Downloads, checks and unpacks spezado; `progress` hears the share done, 0 to 1. Throws what went wrong.
  Future<File> install({void Function(double share)? progress}) async {
    if (await binary() case final installed?) return installed;
    final archive = spezadoArchives[platform] ?? (throw const InstallException('no spezado release for this device'));
    final home = await _home();
    final url = Uri.parse('https://github.com/spezado/spezado/releases/download/v$spezadoVersion/${archive.file}');
    final client = http.Client();
    final List<int> bytes;
    try {
      final response = await client.send(http.Request('GET', url)).timeout(patience);
      if (response.statusCode != 200) throw InstallException('$url: ${response.statusCode}');
      final total = response.contentLength ?? 0;
      final received = <int>[];
      await for (final chunk in response.stream.timeout(patience)) {
        received.addAll(chunk);
        if (total > 0) progress?.call(received.length / total);
      }
      bytes = received;
    } on http.ClientException catch (error) {
      // Broken off on the way, too. Without the address it came from, which is long and signed.
      throw InstallException('$url: ${error.message}');
    } on IOException catch (error) {
      throw InstallException('$url: $error');
    } on TimeoutException {
      throw InstallException('$url: no answer for ${patience.inSeconds} seconds');
    } finally {
      client.close();
    }
    if (sha256.convert(bytes).toString() != archive.sha256) {
      throw InstallException('${archive.file}: the checksum does not match – not installed');
    }
    final unpacked = await Directory.systemTemp.createTemp('spezado-');
    // Beside its place, and there only when it is whole: a program is taken for installed once it is there.
    final part = Directory('${home.parent.path}/part-$version');
    try {
      if (await part.exists()) await part.delete(recursive: true);
      await part.create(recursive: true);
      final file = File('${unpacked.path}/${archive.file}');
      await file.writeAsBytes(bytes);
      // tar unpacks both: .tar.gz, and on Windows (bsdtar) .zip.
      final tar = await Process.run('tar', ['-xf', file.path, '-C', unpacked.path]);
      if (tar.exitCode != 0) throw InstallException('tar: ${tar.stderr}');
      final folder = archive.file.replaceAll(RegExp(r'\.(tar\.gz|zip)$'), '');
      await for (final entry in Directory('${unpacked.path}/$folder').list()) {
        final name = entry.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);
        if (entry is File) await entry.copy('${part.path}/$name');
        if (entry is Directory) await _copy(entry, Directory('${part.path}/$name'));
      }
      if (!Platform.isWindows) await Process.run('chmod', ['+x', '${part.path}/spezado']);
      // What an earlier try left there has no program in it.
      if (await home.exists()) await home.delete(recursive: true);
      await part.rename(home.path);
    } finally {
      await unpacked.delete(recursive: true);
    }
    progress?.call(1);
    return await binary() ?? (throw InstallException('${archive.file}: no program in it'));
  }

  static Future<void> _copy(Directory from, Directory to) async {
    await to.create(recursive: true);
    await for (final entry in from.list()) {
      final name = entry.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);
      if (entry is File) await entry.copy('${to.path}/$name');
      if (entry is Directory) await _copy(entry, Directory('${to.path}/$name'));
    }
  }

  /// Whether the app has installed a version before the one it installs now.
  Future<bool> hasOlder() async {
    if (binaryOverride != null) return false;
    final all = Directory('${(await getApplicationSupportDirectory()).path}/spezado');
    if (!await all.exists()) return false;
    return all.list().any((entry) {
      final name = entry.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty);
      return entry is Directory && isOlder(name, spezadoVersion);
    });
  }

  /// Ends the spezado of an earlier version that this app installed and that still runs. One from elsewhere is left
  /// alone: the person quits it.
  Future<void> stopOlder() async {
    if (binaryOverride != null) return;
    (await _older()).forEach(Process.killPid);
    for (var i = 0; i < 40 && await versionAt(address) != null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }

  /// Whether a spezado of an earlier version that this app installed runs.
  Future<bool> runsOlder() async => binaryOverride == null && (await _older()).isNotEmpty;

  Future<List<int>> _older() async {
    final all = _plain('${(await getApplicationSupportDirectory()).path}/spezado/');
    final current = _plain('${(await _home()).path}/');
    return [
      for (final (pid, program) in await _programs())
        if (_plain(program) case final path when path.startsWith(all) && !path.startsWith(current)) pid,
    ];
  }

  /// A path to compare: Windows writes it either way and does not tell capitals apart.
  static String _plain(String path) => Platform.isWindows ? path.replaceAll('/', r'\').toLowerCase() : path;

  /// The programs that run, each with its process and its whole path.
  static Future<List<(int, String)>> _programs() async {
    if (Platform.isLinux) {
      final found = <(int, String)>[];
      await for (final entry in Directory('/proc').list()) {
        final pid = int.tryParse(entry.uri.pathSegments.lastWhere((segment) => segment.isNotEmpty));
        if (pid == null) continue;
        try {
          found.add((pid, await Link('/proc/$pid/exe').target()));
        } on FileSystemException {
          // Somebody else's, or gone by now.
        }
      }
      return found;
    }
    final ProcessResult listed;
    if (Platform.isWindows) {
      listed = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        r'[Console]::OutputEncoding = [Text.Encoding]::UTF8; '
            r'Get-Process spezado, spezado-tray -ErrorAction SilentlyContinue | '
            r'ForEach-Object { [string]$_.Id + " " + $_.Path }',
      ], stdoutEncoding: utf8);
    } else {
      listed = await Process.run('ps', ['-axo', 'pid=,comm='], stdoutEncoding: utf8);
    }
    return [
      for (final line in const LineSplitter().convert(listed.stdout as String))
        // One that ended stays listed on macOS, without its name, as long as the app that started it runs.
        if (!line.endsWith('<defunct>'))
          if (RegExp(r'^\s*(\d+)\s+(.+?)\s*$').firstMatch(line) case final match?) (int.parse(match[1]!), match[2]!),
    ];
  }

  /// A pairing code the app makes up and gives spezado when starting it.
  static String newPairingCode() {
    final random = Random.secure();
    return List.generate(24, (_) => random.nextInt(16).toRadixString(16)).join();
  }

  /// Starts spezado on its own, so that it keeps running when the app closes; with `pairing` as its pairing code.
  /// Returns its process.
  Future<int> start({String? pairing}) async {
    final program = await binary() ?? (throw const InstallException('spezado is not installed'));
    final command = [program.path, ..._directory, hasTray ? 'tray' : 'serve', '--port', '$port'];
    // What it says when it cannot start goes to a file: a pipe would break once the app closes. The shell makes way
    // for spezado, which keeps its process.
    final said = await _said();
    await said.parent.create(recursive: true);
    final [first, ...rest] = Platform.isWindows
        ? command
        : ['/bin/sh', '-c', r'said=$1; shift; exec "$@" 2>"$said"', 'sh', said.path, ...command];
    final process = await Process.start(
      first,
      rest,
      environment: {'SPEZADO_PAIRING_CODE': ?pairing},
      mode: ProcessStartMode.detached,
    );
    return process.pid;
  }

  Future<File> _said() async => File('${(await getApplicationSupportDirectory()).path}/spezado/start.log');

  /// Whether this process still runs; null on Windows, where asking is slow and no keychain makes anybody wait.
  Future<bool?> runs(int process) async =>
      Platform.isWindows ? null : (await _programs()).any((program) => program.$1 == process);

  /// Why the spezado started last ended before it answered.
  Future<InstallException> whyEnded() async {
    var said = '';
    try {
      if (!Platform.isWindows) said = utf8.decode(await (await _said()).readAsBytes(), allowMalformed: true).trim();
    } on FileSystemException {
      // Then there is nothing to tell.
    }
    // As spezado says it of the key of a workspace that is there (`folder.rs`).
    if (Platform.isMacOS && said.contains('the key store of this system: ')) return const KeychainException.refused();
    return InstallException(said.isEmpty ? 'spezado ended before it answered' : said);
  }

  /// Starts spezado at login, or stops doing so.
  Future<void> autostart(bool on) async {
    final program = await binary() ?? (throw const InstallException('spezado is not installed'));
    final result = await Process.run(program.path, [..._directory, 'autostart', on ? 'on' : 'off', '--port', '$port']);
    if (result.exitCode != 0) throw InstallException('spezado autostart: ${result.stderr}');
  }

  /// Whether spezado answers at `address`.
  static Future<bool> answers(Uri address) async => await versionAt(address) != null;

  /// The version of the spezado that answers at `address`; null when none does.
  static Future<String?> versionAt(Uri address) async {
    try {
      final response = await http
          .get(address.replace(path: '/api/v1/openapi.json'))
          .timeout(const Duration(seconds: 2));
      if (response.statusCode != 200) return null;
      if (jsonDecode(utf8.decode(response.bodyBytes)) case {'info': {'version': final String version}}) return version;
      return null;
    } on Exception {
      return null;
    }
  }

  /// Whether version `a` comes before `b`; what is no version does not.
  static bool isOlder(String a, String b) {
    List<int>? numbers(String version) {
      final match = RegExp(r'^(\d+)\.(\d+)\.(\d+)').firstMatch(version);
      return match == null ? null : [for (var i = 1; i <= 3; i++) int.parse(match[i]!)];
    }

    final (left, right) = (numbers(a), numbers(b));
    if (left == null || right == null) return false;
    for (var i = 0; i < 3; i++) {
      if (left[i] != right[i]) return left[i] < right[i];
    }
    return false;
  }
}

class InstallException implements Exception {
  const InstallException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// spezado has not got the key of the books from the keychain of macOS, which asks for it after every update.
class KeychainException extends InstallException {
  const KeychainException.refused() : refused = true, super('the keychain did not give spezado its key');
  const KeychainException.asking() : refused = false, super('spezado does not answer yet');

  /// Whether it was refused, so that spezado ended; else spezado most likely still waits for the answer.
  final bool refused;
}
