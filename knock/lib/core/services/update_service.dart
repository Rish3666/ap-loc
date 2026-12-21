import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../update_config.dart';

@immutable
class UpdateRelease {
  const UpdateRelease({
    required this.tagName,
    required this.version,
    required this.name,
    required this.notes,
    required this.htmlUrl,
    required this.apkUrl,
    required this.apkName,
    required this.apkSizeBytes,
    required this.isPreRelease,
    required this.isDraft,
  });

  final String tagName;
  final String version;
  final String name;
  final String notes;
  final String htmlUrl;
  final String apkUrl;
  final String apkName;
  final int apkSizeBytes;
  final bool isPreRelease;
  final bool isDraft;

  String get formattedSize {
    if (apkSizeBytes <= 0) return 'Unknown size';
    final mb = apkSizeBytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    return '${(apkSizeBytes / 1024).toStringAsFixed(0)} KB';
  }
}

@immutable
class UpdateHttpResponse {
  const UpdateHttpResponse({
    required this.statusCode,
    required this.body,
    this.etag,
  });

  final int statusCode;
  final String body;
  final String? etag;
}

typedef UpdateHttpFetcher = Future<UpdateHttpResponse> Function(
  Uri uri, {
  String? etag,
});

enum UpdateCheckStatus { upToDate, updateAvailable, notModified, error }

@immutable
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    required this.currentVersion,
    this.release,
    this.message,
  });

  final UpdateCheckStatus status;
  final String currentVersion;
  final UpdateRelease? release;
  final String? message;
}

/// Pure helpers for numeric version comparison, filtering, and note cleanup.
abstract final class UpdateLogic {
  /// Extracts numeric `x.y.z` components from `v0.0.10`, `knock-v0.0.2`, etc.
  static List<int> parseVersion(String raw) {
    var clean = raw.trim();
    if (clean.startsWith(UpdateConfig.tagPrefix)) {
      clean = clean.substring(UpdateConfig.tagPrefix.length);
    } else if (clean.startsWith('v') || clean.startsWith('V')) {
      clean = clean.substring(1);
    }
    final plusIndex = clean.indexOf('+');
    if (plusIndex >= 0) clean = clean.substring(0, plusIndex);
    final dashIndex = clean.indexOf('-');
    if (dashIndex >= 0) clean = clean.substring(0, dashIndex);

    return clean
        .split('.')
        .map((part) => int.tryParse(part.trim()) ?? 0)
        .toList(growable: false);
  }

  /// Returns `> 0` if `a > b`, `< 0` if `a < b`, `0` if equal.
  static int compareVersions(String a, String b) {
    final pa = parseVersion(a);
    final pb = parseVersion(b);
    final maxLen = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < maxLen; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  /// Picks the newest matching release strictly greater than [currentVersion].
  static UpdateRelease? pickNewestUpdate(
    String jsonBody, {
    required String currentVersion,
    String tagPrefix = UpdateConfig.tagPrefix,
    String? apkAssetPrefix,
    List<String> apkAssetPrefixes = UpdateConfig.apkAssetPrefixes,
    bool includePreReleases = UpdateConfig.includePreReleases,
  }) {
    final decoded = jsonDecode(jsonBody);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Expected JSON array of releases.');
    }

    UpdateRelease? best;
    for (final entry in decoded) {
      if (entry is! Map<String, dynamic>) continue;
      final isDraft = entry['draft'] == true;
      if (isDraft) continue;

      final isPre = entry['prerelease'] == true;
      if (isPre && !includePreReleases) continue;

      final tag = (entry['tag_name'] as String? ?? '').trim();
      if (!tag.startsWith(tagPrefix)) continue;

      final version = tag.substring(tagPrefix.length).trim();
      if (compareVersions(version, currentVersion) <= 0) continue;

      final assets = entry['assets'];
      if (assets is! List<dynamic>) continue;

      final allowedPrefixes = apkAssetPrefix != null
          ? <String>[apkAssetPrefix]
          : apkAssetPrefixes;
      Map<String, dynamic>? matchedAsset;
      for (final asset in assets) {
        if (asset is! Map<String, dynamic>) continue;
        final name = (asset['name'] as String? ?? '').trim();
        final lowerName = name.toLowerCase();
        final url = (asset['browser_download_url'] as String? ?? '').trim();
        final prefixMatch = allowedPrefixes.any(
          (prefix) => lowerName.startsWith(prefix.toLowerCase()),
        );
        if (prefixMatch &&
            lowerName.endsWith('.apk') &&
            isAllowedDownloadUrl(url)) {
          matchedAsset = asset;
          break;
        }
      }
      if (matchedAsset == null) continue;

      final candidate = UpdateRelease(
        tagName: tag,
        version: version,
        name: (entry['name'] as String? ?? tag).trim(),
        notes: stripMarkdown((entry['body'] as String? ?? '').trim()),
        htmlUrl: (entry['html_url'] as String? ?? UpdateConfig.releasesWebUrl)
            .trim(),
        apkUrl: (matchedAsset['browser_download_url'] as String).trim(),
        apkName: (matchedAsset['name'] as String).trim(),
        apkSizeBytes: (matchedAsset['size'] as num?)?.toInt() ?? 0,
        isPreRelease: isPre,
        isDraft: false,
      );

      if (best == null || compareVersions(candidate.version, best.version) > 0) {
        best = candidate;
      }
    }
    return best;
  }

  /// Allows ONLY `https` URLs hosted on GitHub release domains
  /// (`github.com`, `*.github.com`, `*.githubusercontent.com` — e.g.
  /// `release-assets.githubusercontent.com` and `objects.githubusercontent.com`).
  static bool isAllowedDownloadUrl(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 'github.com' ||
        host.endsWith('.github.com') ||
        host.endsWith('.githubusercontent.com');
  }

  static bool shouldAutoCheck({
    required DateTime? lastCheck,
    required DateTime now,
    Duration interval = UpdateConfig.autoCheckInterval,
  }) {
    if (lastCheck == null) return true;
    return now.difference(lastCheck) >= interval;
  }

  static bool isSnoozed({
    required String version,
    required String? snoozedVersion,
    required DateTime? snoozedUntil,
    required DateTime now,
  }) {
    if (snoozedVersion == null || snoozedUntil == null) return false;
    if (snoozedVersion != version) return false;
    return now.isBefore(snoozedUntil);
  }

  static String stripMarkdown(String input) {
    if (input.isEmpty) return 'No release notes provided.';
    final lines = input.split('\n').map((line) {
      var s = line.trimRight();
      s = s.replaceFirst(RegExp(r'^#{1,6}\s+'), '');
      s = s.replaceAll('**', '');
      s = s.replaceAll('__', '');
      s = s.replaceAll('`', '');
      s = s.replaceFirst(RegExp(r'^\s*[-*]\s+'), '• ');
      return s;
    });
    return lines.join('\n').trim();
  }
}

/// Native bridge over `MethodChannel("knock/updater")`.
class KnockUpdaterPlatform {
  static const MethodChannel _channel = MethodChannel('knock/updater');

  Future<String> getVersionName() async {
    try {
      final version = await _channel.invokeMethod<String>('getVersionName');
      return (version == null || version.trim().isEmpty) ? '0.0.0' : version.trim();
    } on MissingPluginException {
      return '0.0.0';
    } on PlatformException {
      return '0.0.0';
    }
  }

  Future<bool> openUrl(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', <String, String>{
        'url': url,
      });
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> canInstallPackages() async {
    try {
      final ok = await _channel.invokeMethod<bool>('canInstallPackages');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openInstallSettings() async {
    try {
      final ok = await _channel.invokeMethod<bool>('openInstallSettings');
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<String?> getUpdateCacheDir() async {
    try {
      final path = await _channel.invokeMethod<String>('getUpdateCacheDir');
      return (path == null || path.trim().isEmpty) ? null : path.trim();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<bool> installApk(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', <String, String>{
        'path': path,
      });
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      rethrow;
    }
  }
}

/// Pure `dart:io` GitHub Releases checker + streaming APK downloader.
class KnockUpdateService {
  KnockUpdateService({
    UpdateHttpFetcher? fetcher,
    KnockUpdaterPlatform? platform,
  }) : _fetcher = fetcher ?? _defaultFetch,
       _platform = platform ?? KnockUpdaterPlatform();

  final UpdateHttpFetcher _fetcher;
  final KnockUpdaterPlatform _platform;

  static const String _apkFileName = 'knock-update.apk';

  static Future<UpdateHttpResponse> _defaultFetch(
    Uri uri, {
    String? etag,
  }) async {
    final client = HttpClient()..connectionTimeout = UpdateConfig.requestTimeout;
    try {
      final request = await client.getUrl(uri).timeout(UpdateConfig.requestTimeout);
      request.headers.set('Accept', 'application/vnd.github+json');
      request.headers.set('User-Agent', 'locopin-prof-app');
      if (etag != null && etag.isNotEmpty) {
        request.headers.set('If-None-Match', etag);
      }
      final response = await request.close().timeout(UpdateConfig.requestTimeout);
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(UpdateConfig.requestTimeout);
      return UpdateHttpResponse(
        statusCode: response.statusCode,
        body: body,
        etag: response.headers.value('etag'),
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<({UpdateCheckResult result, String? etag})> checkForUpdates({
    required String currentVersion,
    String? etag,
  }) async {
    try {
      final resp = await _fetcher(
        Uri.parse(UpdateConfig.releasesApiUrl),
        etag: etag,
      );

      if (resp.statusCode == 304) {
        return (
          result: UpdateCheckResult(
            status: UpdateCheckStatus.notModified,
            currentVersion: currentVersion,
            message: "You're up to date (v$currentVersion)",
          ),
          etag: etag,
        );
      }
      if (resp.statusCode == 403) {
        return (
          result: UpdateCheckResult(
            status: UpdateCheckStatus.error,
            currentVersion: currentVersion,
            message: 'GitHub rate limit reached. Try again later.',
          ),
          etag: etag,
        );
      }
      if (resp.statusCode == 404) {
        return (
          result: UpdateCheckResult(
            status: UpdateCheckStatus.error,
            currentVersion: currentVersion,
            message: 'No releases found on GitHub.',
          ),
          etag: etag,
        );
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        return (
          result: UpdateCheckResult(
            status: UpdateCheckStatus.error,
            currentVersion: currentVersion,
            message: 'Could not check updates (HTTP ${resp.statusCode}).',
          ),
          etag: etag,
        );
      }

      final newest = UpdateLogic.pickNewestUpdate(
        resp.body,
        currentVersion: currentVersion,
      );
      if (newest == null) {
        return (
          result: UpdateCheckResult(
            status: UpdateCheckStatus.upToDate,
            currentVersion: currentVersion,
            message: "You're up to date (v$currentVersion)",
          ),
          etag: resp.etag,
        );
      }

      return (
        result: UpdateCheckResult(
          status: UpdateCheckStatus.updateAvailable,
          currentVersion: currentVersion,
          release: newest,
          message: 'Update available: v${newest.version}',
        ),
        etag: resp.etag,
      );
    } on TimeoutException {
      return (
        result: UpdateCheckResult(
          status: UpdateCheckStatus.error,
          currentVersion: currentVersion,
          message: 'Connection timed out. Check your internet and try again.',
        ),
        etag: etag,
      );
    } on SocketException {
      return (
        result: UpdateCheckResult(
          status: UpdateCheckStatus.error,
          currentVersion: currentVersion,
          message: 'Offline. Connect to the internet to check for updates.',
        ),
        etag: etag,
      );
    } on FormatException {
      return (
        result: UpdateCheckResult(
          status: UpdateCheckStatus.error,
          currentVersion: currentVersion,
          message: 'Unexpected response from GitHub. Try again later.',
        ),
        etag: etag,
      );
    } catch (_) {
      return (
        result: UpdateCheckResult(
          status: UpdateCheckStatus.error,
          currentVersion: currentVersion,
          message: 'Could not check for updates right now.',
        ),
        etag: etag,
      );
    }
  }

  Future<Directory> _resolveCacheDir() async {
    final nativeDir = await _platform.getUpdateCacheDir();
    if (nativeDir != null) {
      final dir = Directory(nativeDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return dir;
    }
    return Directory.systemTemp;
  }

  Future<File> resolveCachedApkFile() async {
    final dir = await _resolveCacheDir();
    return File('${dir.path}${Platform.pathSeparator}$_apkFileName');
  }

  File get cachedApkFile =>
      File('${Directory.systemTemp.path}${Platform.pathSeparator}$_apkFileName');

  /// Deletes any previously downloaded update APK cleanly.
  Future<void> cleanupCachedApk() async {
    try {
      final dir = await _resolveCacheDir();
      final f = File('${dir.path}${Platform.pathSeparator}$_apkFileName');
      if (await f.exists()) {
        await f.delete();
      }
      final part = File('${dir.path}${Platform.pathSeparator}$_apkFileName.part');
      if (await part.exists()) {
        await part.delete();
      }
    } catch (_) {}
    try {
      final fallback = cachedApkFile;
      if (await fallback.exists()) {
        await fallback.delete();
      }
    } catch (_) {}
  }

  /// Streams [release.apkUrl] into `cacheDir/updates/knock-update.apk`
  /// (falling back to `Directory.systemTemp` in unit tests) using a `.part`
  /// file renamed atomically after size verification.
  Future<File> downloadApk(
    UpdateRelease release, {
    required void Function(double progress) onProgress,
  }) async {
    if (!UpdateLogic.isAllowedDownloadUrl(release.apkUrl)) {
      throw const FormatException('Blocked untrusted download URL.');
    }

    final dir = await _resolveCacheDir();
    final file = File('${dir.path}${Platform.pathSeparator}$_apkFileName');
    final partFile = File('${dir.path}${Platform.pathSeparator}$_apkFileName.part');
    await cleanupCachedApk();

    final client = HttpClient()..connectionTimeout = UpdateConfig.requestTimeout;
    try {
      var uri = Uri.parse(release.apkUrl);
      HttpClientResponse? response;

      for (var redirects = 0; redirects < 6; redirects++) {
        if (!UpdateLogic.isAllowedDownloadUrl(uri.toString())) {
          throw const FormatException('Blocked redirect to untrusted host.');
        }
        final req = await client.getUrl(uri).timeout(UpdateConfig.requestTimeout);
        req.followRedirects = false;
        req.headers.set('User-Agent', 'locopin-prof-app');
        final res = await req.close().timeout(UpdateConfig.requestTimeout);

        if (res.isRedirect) {
          final location = res.headers.value(HttpHeaders.locationHeader);
          if (location == null || location.isEmpty) {
            throw const FormatException('Redirect missing Location header.');
          }
          uri = uri.resolve(location);
          continue;
        }
        response = res;
        break;
      }

      if (response == null || response.statusCode != 200) {
        throw HttpException(
          'Download failed (HTTP ${response?.statusCode ?? 0}).',
        );
      }

      final totalBytes = release.apkSizeBytes > 0
          ? release.apkSizeBytes
          : (response.contentLength > 0 ? response.contentLength : 0);

      final sink = partFile.openWrite();
      var received = 0;
      var lastReportedPercent = -1;
      try {
        await for (final chunk in response.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          received += chunk.length;
          if (totalBytes > 0) {
            final pct = ((received / totalBytes) * 100).round().clamp(0, 100);
            if (pct != lastReportedPercent) {
              lastReportedPercent = pct;
              onProgress((received / totalBytes).clamp(0.0, 1.0));
            }
          }
        }
      } finally {
        await sink.flush();
        await sink.close();
      }

      final actualSize = await partFile.length();
      if (actualSize == 0) {
        await cleanupCachedApk();
        throw const FormatException('Downloaded file was empty.');
      }
      if (release.apkSizeBytes > 0 && actualSize != release.apkSizeBytes) {
        await cleanupCachedApk();
        throw const FormatException('Downloaded file size did not match.');
      }

      if (await file.exists()) {
        await file.delete();
      }
      await partFile.rename(file.path);

      onProgress(1.0);
      return file;
    } catch (_) {
      await cleanupCachedApk();
      rethrow;
    } finally {
      client.close(force: true);
    }
  }

  KnockUpdaterPlatform get platform => _platform;
}
