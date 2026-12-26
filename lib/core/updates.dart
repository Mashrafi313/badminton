import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A version that can be downloaded, as described by its version.json.
class Release {
  const Release({
    required this.build,
    required this.version,
    required this.notes,
    required this.sha256,
  });

  factory Release.fromJson(Map<String, dynamic> json) => Release(
    build: json['build'] as int,
    version: json['version'] as String,
    notes: json['notes'] as String? ?? '',
    sha256: json['sha256'] as String,
  );

  final int build;
  final String version;
  final String notes;

  /// Of the APK, to notice a broken download.
  final String sha256;
}

typedef Installed = ({int build, String version});

/// Where new versions come from.
abstract class ReleaseSource {
  Future<Installed> installed();
  Future<Release> latest();

  /// Reports progress from 0 to 1.
  Future<void> download(Release release, void Function(double) onProgress);

  /// Opens Android's installer. False when the file is damaged.
  Future<bool> install(Release release);
}

/// The newest release of a public GitHub repository. tool/make_release.py
/// makes the two files that each release needs.
class GitHubReleases implements ReleaseSource {
  static const _base = String.fromEnvironment(
    'UPDATE_URL',
    defaultValue:
        'https://github.com/Mashrafi313/badminton/releases/latest/download',
  );
  static const _methods = MethodChannel('badminton/updates');

  static bool get isAvailable =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final HttpClient _http = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15);
  late String _folder;

  static String _file(Release release) => 'Badminton-${release.build}.apk';

  @override
  Future<Installed> installed() async {
    final info = (await _methods.invokeMapMethod<String, Object?>(
      'installed',
    ))!;
    _folder = info['folder']! as String;
    return (
      build: info['build']! as int,
      version: info['version'] as String? ?? '',
    );
  }

  Future<HttpClientResponse> _get(String file) async {
    final request = await _http.getUrl(Uri.parse('$_base/$file'));
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      unawaited(response.drain<void>());
      throw HttpException('$file: ${response.statusCode}');
    }
    return response;
  }

  @override
  Future<Release> latest() async {
    final response = await _get('version.json');
    final text = await utf8.decodeStream(response);
    return Release.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  @override
  Future<void> download(
    Release release,
    void Function(double) onProgress,
  ) async {
    final response = await _get('Badminton.apk');
    final total = response.contentLength;
    var received = 0;
    final file = File('$_folder/${_file(release)}').openWrite();
    try {
      // A connection that goes quiet should fail, not wait for ever.
      await file.addStream(
        response.timeout(const Duration(seconds: 30)).map((bytes) {
          received += bytes.length;
          if (total > 0) onProgress(received / total);
          return bytes;
        }),
      );
    } finally {
      await file.close();
    }
  }

  @override
  Future<bool> install(Release release) async =>
      await _methods.invokeMethod<bool>('install', {
        'file': _file(release),
        'sha256': release.sha256,
      }) ??
      false;
}

enum UpdateStage { unknown, checking, current, available, downloading, ready }

/// Finds, downloads and installs new versions of the game.
class Updates extends ChangeNotifier {
  Updates(this._source);

  final ReleaseSource _source;

  UpdateStage stage = UpdateStage.unknown;
  Installed? installed;

  /// Set once a newer version has been found.
  Release? release;
  double progress = 0;

  /// The last step did not work, most often because there is no internet.
  bool hasFailed = false;

  Future<void> check() async {
    if (stage != UpdateStage.unknown && stage != UpdateStage.current) return;
    _enter(UpdateStage.checking);
    try {
      final mine = installed ??= await _source.installed();
      // Shown straight away, without waiting for the internet.
      notifyListeners();
      final latest = await _source.latest();
      if (latest.build > mine.build) release = latest;
      _enter(release == null ? UpdateStage.current : UpdateStage.available);
    } on Object catch (error) {
      _fail(UpdateStage.unknown, error);
    }
  }

  /// Downloads if that has not been done, then opens the installer.
  Future<void> install() async {
    final release = this.release;
    if (release == null || stage == UpdateStage.downloading) return;
    try {
      if (stage != UpdateStage.ready) {
        progress = 0;
        _enter(UpdateStage.downloading);
        await _source.download(release, _onProgress);
      }
      if (!await _source.install(release)) {
        throw const FormatException('The download is damaged');
      }
      _enter(UpdateStage.ready);
    } on Object catch (error) {
      _fail(UpdateStage.available, error);
    }
  }

  void _onProgress(double value) {
    // Whole percents are enough, and save hundreds of rebuilds.
    if ((value * 100).floor() == (progress * 100).floor()) return;
    progress = value;
    notifyListeners();
  }

  void _enter(UpdateStage next) {
    stage = next;
    hasFailed = false;
    notifyListeners();
  }

  void _fail(UpdateStage next, Object error) {
    debugPrint('Update: $error');
    stage = next;
    hasFailed = true;
    notifyListeners();
  }
}
