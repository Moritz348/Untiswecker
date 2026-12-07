import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

const _latestRelease =
    'https://api.github.com/repos/Moritz348/Untiswecker/releases/latest';

class Update {
  const Update(this.version, this.url);
  final String version;
  final Uri url;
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

/// Returns null if the installed app is up to date.
Future<Update?> findUpdate() async {
  final response = await http.get(
    Uri.parse(_latestRelease),
    headers: {'Accept': 'application/vnd.github+json'},
  ).timeout(const Duration(seconds: 20));
  if (response.statusCode == 404) return null; // No release yet.
  if (response.statusCode != 200) {
    throw HttpException('GitHub: HTTP ${response.statusCode}');
  }
  final release = jsonDecode(response.body) as Map<String, dynamic>;
  final version = release['tag_name'] as String;
  if (!isNewer(version, await installedVersion())) return null;
  for (final asset in release['assets'] as List) {
    if ((asset['name'] as String).endsWith('.apk')) {
      return Update(
        version,
        Uri.parse(asset['browser_download_url'] as String),
      );
    }
  }
  return null;
}

/// Downloads the APK and opens Android's installer.
Future<void> installUpdate(
  Update update,
  void Function(double progress) onProgress,
) async {
  final client = http.Client();
  try {
    final response = await client.send(http.Request('GET', update.url));
    if (response.statusCode != 200) {
      throw HttpException('Download: HTTP ${response.statusCode}');
    }
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/untiswecker-update.apk');
    final sink = file.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        final total = response.contentLength;
        if (total != null && total > 0) onProgress(received / total);
      }
    } finally {
      await sink.close();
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
