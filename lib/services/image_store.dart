import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:lessons_tracker/services/link_info.dart' show requestHeaders;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Resource images on disk, one file per resource: images/<resourceId>.
final _directory = getApplicationSupportDirectory().then(
  (root) => Directory(p.join(root.path, 'images')).create(recursive: true),
);

/// Downloads in progress, so the same image is never fetched twice at once.
final _pending = <int, Future<File?>>{};

Future<File> _fileFor(int id) async {
  return File(p.join((await _directory).path, '$id'));
}

/// The local copy, downloaded first if missing. Null if it can't be fetched,
/// in which case the next call tries again.
Future<File?> resourceImage(int id, String url) {
  return _pending[id] ??= _load(id, url).whenComplete(() {
    _pending.remove(id);
  });
}

Future<File?> _load(int id, String url) async {
  try {
    final file = await _fileFor(id);
    if (await file.exists()) return file;

    final response = await http
        .get(Uri.parse(url), headers: requestHeaders)
        .timeout(const Duration(seconds: 15));
    final contentType = response.headers['content-type'] ?? '';
    if (response.statusCode != 200 || !contentType.startsWith('image/')) {
      return null;
    }

    // Write then rename, so a half-written file is never used.
    final partial = File('${file.path}.part');
    await partial.writeAsBytes(response.bodyBytes, flush: true);
    return await partial.rename(file.path);
  } catch (_) {
    return null;
  }
}

Future<void> deleteResourceImage(int id) async {
  final file = await _fileFor(id);
  if (await file.exists()) await file.delete();
}
