/// GitHub Releases updater configuration for **locopin(prof.)** only.
///
/// Matches ONLY tags starting with `knock-v` (preserving upgrade discovery for
/// existing `v0.0.5` installs) and `.apk` assets starting with `locopin`,
/// `locopin(prof.)`, `locopin.prof.`, or legacy `knock-` so it never offers
/// `knockit-v*` or Campus Mapper survey releases.
abstract final class UpdateConfig {
  static const String releasesOwner = 'Rish3666';
  static const String releasesRepo = 'ap-loc';
  static const String tagPrefix = 'knock-v';
  static const String apkAssetPrefix = 'locopin';
  static const List<String> apkAssetPrefixes = <String>[
    'locopin(prof.)',
    'locopin.prof.',
    'locopin',
    'knock-',
  ];
  static const bool includePreReleases = true;

  static const Duration autoCheckInterval = Duration(hours: 12);
  static const Duration snoozeDuration = Duration(hours: 24);
  static const Duration requestTimeout = Duration(seconds: 10);

  static String get releasesApiUrl =>
      'https://api.github.com/repos/$releasesOwner/$releasesRepo/releases?per_page=20';

  static String get releasesWebUrl =>
      'https://github.com/$releasesOwner/$releasesRepo/releases';
}
