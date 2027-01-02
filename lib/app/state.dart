// SPDX-License-Identifier: MIT
// The state of the app: where spezado runs and the token of this device, language and appearance, the books shown,
// the year – and a counter that grows whenever the books change, so that pages read again. The token is kept in the
// system's store of secrets (the keychain on macOS and iOS); everything else in the app's preferences.

import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart' show PlatformException;
import 'package:kernoid_ui/ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api.g.dart';
import '../api/transport.dart';
import '../install/installer.dart';

/// Where `spezado serve` runs by default.
final defaultAddress = Uri.parse('http://127.0.0.1:8048');

/// The oldest spezado this app can talk to.
const oldestSpezado = '0.4.0';

enum Screen { overview, journal, bank, documents, invoices, accounts, reports, review, closing, book }

class AppState extends ChangeNotifier {
  AppState(this._preferences, this._secrets, {String? token, Installer? installer})
    : installer =
          installer ??
          Installer(
            binaryOverride: _binaryOverride.isEmpty ? null : _binaryOverride,
            directory: _directoryOverride.isEmpty ? null : _directoryOverride,
            port: _portOverride,
          ),
      lang =
          _preferences.getString(_langKey) ?? (PlatformDispatcher.instance.locale.languageCode == 'de' ? 'de' : 'en'),
      theme = KThemeMode.values.asNameMap()[_preferences.getString(_themeKey)] ?? KThemeMode.system {
    final address = Uri.tryParse(_preferences.getString(_addressKey) ?? '');
    if (address != null && token != null) {
      _connect(address, token);
    }
  }

  /// For development and tests: a spezado program instead of downloading one, its workspace directory and its
  /// port – `--dart-define=SPEZADO_BINARY=…`, `SPEZADO_DIR`, `SPEZADO_PORT`.
  static const _binaryOverride = String.fromEnvironment('SPEZADO_BINARY');
  static const _directoryOverride = String.fromEnvironment('SPEZADO_DIR');
  static const _portOverride = int.fromEnvironment('SPEZADO_PORT', defaultValue: 8048);

  /// spezado on this device, as the desktop app installs and starts it.
  final Installer installer;

  /// Whether the app can install spezado on this device: the desktop, where spezado has a release.
  bool get canInstall => (Platform.isMacOS || Platform.isWindows || Platform.isLinux) && installer.supported;

  /// The version of the spezado paired with when it is too old for this app, or – empty – when the app installed an
  /// earlier one that does not run; null when all is well.
  String? outdated;

  /// Whether the app can put its own version in the place of the one that is too old.
  bool get canUpdate => canInstall && address == installer.address;

  /// Why the spezado of this app does not answer, where that is the keychain of macOS; null else.
  KeychainException? keychain;

  /// The spezado this app started that has not answered yet: its process, and the pairing code it was given.
  ({int process, String code})? _started;

  /// Whether it is to start at login, where that is still to be set.
  bool? _atLogin;

  Future<void>? _checking;

  /// Looks at the spezado paired with. One the app installed is to be the version this app comes with; any other new
  /// enough to talk to. Starts the app's own if it does not answer – after a restart, when it does not start at login.
  Future<void> check() => _checking ??= _check().whenComplete(() => _checking = null);

  Future<void> _check() async {
    final address = this.address;
    final version = await Installer.versionAt(address);
    // The new version may be there and the earlier one run on, where an update was broken off in between.
    final own =
        canUpdate && await installer.hasOlder() && (await installer.binary() == null || await installer.runsOlder());
    outdated = switch (version) {
      null => own ? '' : null,
      _ => Installer.isOlder(version, own ? installer.version : oldestSpezado) ? version : null,
    };
    if (outdated != null) return notifyListeners();
    if (version != null) return _arrived();
    if (!canUpdate || await installer.binary() == null) return;
    try {
      await _start();
    } on KeychainException {
      return;
    } on InstallException {
      // The page then says that spezado does not answer.
      return loadBooks();
    }
    await _arrived();
  }

  /// spezado answers: what an update that had to wait for the keychain left to do is done, and the books are read.
  Future<void> _arrived() async {
    _started = null;
    _tell(null);
    if (_atLogin case final atLogin?) {
      _atLogin = null;
      try {
        await installer.autostart(atLogin);
      } on InstallException {
        // The books matter more; the menu of spezado sets it, too.
      }
    }
    await loadBooks();
  }

  /// Forgets the spezado started before if it has ended, or nobody can tell.
  Future<void> _forgetEnded() async {
    if (_started case final started? when await installer.runs(started.process) != true) _started = null;
  }

  /// Starts spezado and waits until it answers; returns its pairing code. One started before that still waits for the
  /// keychain is waited for, not started twice: macOS would ask twice. Throws what went wrong.
  Future<String> _start() async {
    _tell(null);
    await _forgetEnded();
    var started = _started;
    if (started == null) {
      final code = Installer.newPairingCode();
      _started = started = (process: await installer.start(pairing: code), code: code);
    }
    final waited = Stopwatch()..start();
    while (!await Installer.answers(installer.address)) {
      if (await installer.runs(started.process) == false) {
        _started = null;
        final why = await installer.whyEnded();
        if (why is KeychainException) _tell(why);
        throw why;
      }
      if (Platform.isMacOS && keychain == null && waited.elapsed > installer.prompt) {
        _tell(const KeychainException.asking());
      }
      // The first start after an update takes the books over, which may take a while.
      if (waited.elapsed > installer.patience) throw keychain ?? const InstallException('spezado does not answer');
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    _tell(null);
    return started.code;
  }

  void _tell(KeychainException? why) {
    if (keychain == why) return;
    keychain = why;
    notifyListeners();
  }

  /// Puts the version this app comes with in the place of the one that is too old, on the same books, and pairs with
  /// it. Downloads first: if that fails, the earlier one runs on.
  Future<void> update({required bool atLogin, void Function(double share)? progress}) async {
    await installer.install(progress: progress);
    await _forgetEnded();
    // Where the new one has been started by an earlier try, the earlier one has ended.
    if (_started == null) await installer.stopOlder();
    await installAndPair(atLogin: atLogin);
    outdated = null;
    await loadBooks();
  }

  /// Installs spezado on this device, starts it, pairs with it and – if `atLogin` – has it start at login. Throws
  /// what went wrong; `progress` hears the share of the download done.
  Future<void> installAndPair({required bool atLogin, void Function(double share)? progress}) async {
    await _forgetEnded();
    if (_started == null && await Installer.answers(installer.address)) throw const InstallException('running');
    await installer.install(progress: progress);
    _atLogin = atLogin;
    final code = await _start();
    _started = null;
    _atLogin = null;
    try {
      await pair(installer.address, code, deviceName());
    } on ApiException catch (error) {
      throw InstallException(error.message);
    }
    await installer.autostart(atLogin);
  }

  /// The state as this device left it.
  static Future<AppState> load() async {
    final secrets = Secrets();
    return AppState(await SharedPreferences.getInstance(), secrets, token: await secrets.token());
  }

  static const _addressKey = 'spezado.address';
  static const _langKey = 'spezado.lang';
  static const _themeKey = 'spezado.theme';

  final SharedPreferences _preferences;
  final Secrets _secrets;

  String lang;
  KThemeMode theme;
  Screen page = Screen.overview;
  int year = DateTime.now().year;

  /// Grows whenever the books change.
  int version = 0;

  Transport? _transport;
  StreamSubscription<String>? _changes;

  /// The API, once this device is paired.
  SpezadoApi? api;

  /// The books of the workspace; null until read.
  List<BooksSummary>? allBooks;

  /// What went wrong reading them.
  String? failure;

  bool get paired => api != null;

  /// The books shown: the first of the workspace.
  BooksSummary? get current => allBooks?.firstOrNull;
  String? get books => current?.id;

  /// What devices dated more than a day ahead in the books shown; none from a spezado before 0.7.
  List<HeldBack> get heldBack => current?.heldBack ?? const [];

  void _connect(Uri address, String token) {
    _changes?.cancel();
    _transport?.close();
    _transport = Transport(address, token: token);
    api = SpezadoApi(_transport!);
    _changes = _transport!.changes().listen((_) => changed());
    check();
  }

  /// Pairs this device with the code `spezado serve` shows; throws what went wrong.
  Future<void> pair(Uri address, String code, String name) async {
    final transport = Transport(address);
    try {
      final paired = await SpezadoApi(transport).pair(
        body: PairRequest(code: code, name: name),
      );
      await _secrets.setToken(paired.token);
      await _preferences.setString(_addressKey, address.toString());
      _connect(address, paired.token);
    } finally {
      transport.close();
    }
    notifyListeners();
  }

  /// Forgets the token, for example when spezado revoked it.
  Future<void> unpair() async {
    await _changes?.cancel();
    _transport?.close();
    _transport = null;
    api = null;
    allBooks = null;
    outdated = null;
    keychain = null;
    await _secrets.setToken(null);
    notifyListeners();
  }

  /// The address paired with, or the default.
  Uri get address {
    final kept = _preferences.getString(_addressKey);
    return kept == null || kept.isEmpty ? defaultAddress : Uri.tryParse(kept) ?? defaultAddress;
  }

  Future<void> loadBooks() async {
    final api = this.api;
    if (api == null || outdated != null) return;
    try {
      allBooks = await api.books();
      failure = null;
    } on ApiException catch (error) {
      if (error.unauthorised) return unpair();
      failure = error.message;
    }
    notifyListeners();
  }

  /// The books changed: pages read again.
  void changed() {
    version++;
    loadBooks();
  }

  void go(Screen to) {
    page = to;
    notifyListeners();
    // Their time may have come, which changes nothing in the books.
    if (heldBack.isNotEmpty) loadBooks();
  }

  void setYear(int to) {
    year = to;
    notifyListeners();
  }

  void setLang(String to) {
    lang = to;
    _preferences.setString(_langKey, to);
    notifyListeners();
  }

  void setTheme(KThemeMode to) {
    theme = to;
    _preferences.setString(_themeKey, to.name);
    notifyListeners();
  }

  /// A name for this device when pairing.
  static String deviceName() {
    try {
      return 'spezado ${Platform.operatingSystem} ${Platform.localHostname}'.trim();
    } on Object {
      return 'spezado app';
    }
  }

  @override
  void dispose() {
    _changes?.cancel();
    _transport?.close();
    super.dispose();
  }
}

/// Hands the state down the tree; widgets that read it rebuild when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// The state without rebuilding when it changes – for callbacks.
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

/// The token of this device in the system's store of secrets. On macOS the login keychain, not the data protection
/// keychain: that one needs Keychain Sharing and with it a provisioning profile for every Mac the app runs on.
class Secrets {
  Secrets([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(accountName: 'spezado'),
            mOptions: MacOsOptions(accountName: 'spezado', usesDataProtectionKeychain: false),
          );

  static const _tokenKey = 'spezado.token';

  final FlutterSecureStorage _storage;

  /// The token; null, too, where the person refuses the app its own entry: macOS asks for it after every update of
  /// the app. The app then offers to pair instead of staying blank, and asks again when it next starts.
  Future<String?> token() async {
    try {
      return await _storage.read(key: _tokenKey);
    } on PlatformException {
      return null;
    }
  }

  Future<void> setToken(String? token) =>
      token == null ? _storage.delete(key: _tokenKey) : _storage.write(key: _tokenKey, value: token);
}
