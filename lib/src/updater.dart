import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import 'i18n.dart';
import 'notify.dart';
import 'store.dart';

const _latestRelease =
    'https://api.github.com/repos/Moritz348/Untiswecker/releases/latest';

class Update {
  const Update(this.version, this.url, {this.notes = '', this.size});
  final String version;
  final Uri url;

  /// The release text from GitHub, in Markdown.
  final String notes;

  /// Download size in bytes, if GitHub reports it.
  final int? size;

  Map<String, dynamic> toJson() => {
    'version': version,
    'url': '$url',
    'notes': notes,
    'size': size,
  };

  factory Update.fromJson(Map<String, dynamic> j) => Update(
    j['version'] as String,
    Uri.parse(j['url'] as String),
    notes: j['notes'] as String? ?? '',
    size: j['size'] as int?,
  );
}

/// Compares versions such as "v1.0.12" and "1.0.9".
bool isNewer(String candidate, String current) {
  List<int> parts(String v) => v
      .replaceFirst(RegExp('^v'), '')
      .split('+')
      .first
      .split('.')
      .map((p) => int.tryParse(p) ?? 0)
      .toList();
  final a = parts(candidate), b = parts(current);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

Future<String> installedVersion() async =>
    (await PackageInfo.fromPlatform()).version;

/// Reads the latest GitHub release. Returns null if it is not newer than
/// [current].
Update? parseRelease(Map<String, dynamic> release, String current) {
  final version = release['tag_name'] as String;
  if (!isNewer(version, current)) return null;
  for (final asset in release['assets'] as List) {
    if ((asset['name'] as String).endsWith('.apk')) {
      return Update(
        version,
        Uri.parse(asset['browser_download_url'] as String),
        notes: (release['body'] as String? ?? '').trim(),
        size: asset['size'] as int?,
      );
    }
  }
  return null;
}

/// Returns null if the installed app is up to date. Saves the result so the
/// home screen can show it right away next time.
Future<Update?> findUpdate({http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final response = await c
        .get(
          Uri.parse(_latestRelease),
          headers: {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 20));
    Update? update;
    if (response.statusCode == 200) {
      update = parseRelease(
        jsonDecode(response.body) as Map<String, dynamic>,
        await installedVersion(),
      );
    } else if (response.statusCode != 404) {
      // 404 means there is no release yet.
      throw HttpException('GitHub: HTTP ${response.statusCode}');
    }
    await (await Store.open()).saveUpdateCheck(update?.toJson());
    return update;
  } finally {
    if (client == null) c.close();
  }
}

/// The update found by the last check, if it is still newer.
Future<Update?> savedUpdate(Store store) async {
  final saved = store.availableUpdate;
  if (saved == null) return null;
  final update = Update.fromJson(saved);
  return isNewer(update.version, await installedVersion()) ? update : null;
}

/// Checks at most every [every] and notifies once per new version.
/// Used by the background check, so it never throws.
Future<void> checkForUpdateInBackground({
  Duration every = const Duration(hours: 6),
}) async {
  if (!Platform.isAndroid) return;
  try {
    final store = await Store.open();
    if (!store.autoUpdateCheck) return;
    final last = store.lastUpdateCheck;
    if (last != null && DateTime.now().difference(last) < every) return;
    final update = await findUpdate();
    if (update != null && store.notifiedUpdate != update.version) {
      await store.setNotifiedUpdate(update.version);
      await showUpdateAvailable(update.version);
    }
  } catch (_) {
    // Tried again at the next check.
  }
}

/// Android must allow this app to install apps before an update can run.
/// Returns false if the user did not allow it.
Future<bool> allowInstalling() async {
  if (await Permission.requestInstallPackages.isGranted) return true;
  return (await Permission.requestInstallPackages.request()).isGranted;
}

/// Downloads the APK and opens Android's installer.
Future<void> installUpdate(
  Update update,
  void Function(double progress) onProgress,
) async {
  if (!await allowInstalling()) {
    throw FileSystemException(
      tr(
        'Allow "Install unknown apps" for Untiswecker in the phone settings, then try again.',
        'Erlaube „Unbekannte Apps installieren“ für Untiswecker in den Handy-Einstellungen und versuche es dann nochmal.',
      ),
    );
  }
  final client = http.Client();
  try {
    final response = await client.send(http.Request('GET', update.url));
    if (response.statusCode != 200) {
      throw HttpException('Download: HTTP ${response.statusCode}');
    }
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/untiswecker-update.apk');
    final sink = file.openWrite();
    final total = response.contentLength ?? update.size;
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total != null && total > 0) onProgress(received / total);
      }
    } finally {
      await sink.close();
    }
    if (total != null && received != total) {
      throw HttpException(
        tr(
          'Download incomplete, try again.',
          'Download unvollständig, versuche es nochmal.',
        ),
      );
    }
    final result = await OpenFilex.open(
      file.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw FileSystemException(result.message);
    }
  } finally {
    client.close();
  }
}
