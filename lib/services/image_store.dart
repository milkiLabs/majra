import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:majra/services/link_info.dart' show requestHeaders;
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

// Try to load the image from disk, downloading it if it doesn't exist.
// Returns null if the download fails or the response is not an image.
Future<File?> _load(int id, String url) async {
  try {
    final localFile = await _loadFromDisk(id);
    if (localFile != null) return localFile;

    final imageBytes = await _fetchImage(url);
    if (imageBytes == null) return null;

    return await _saveToDisk(id, imageBytes);
  } catch (_) {
    return null;
  }
}

Future<File?> _loadFromDisk(int id) async {
  final file = await _fileFor(id);
  if (await file.exists()) return file;
  return null;
}

Future<List<int>?> _fetchImage(String url) async {
  final response = await http
      .get(Uri.parse(url), headers: requestHeaders)
      .timeout(const Duration(seconds: 30));
  final contentType = response.headers['content-type'] ?? '';
  if (response.statusCode != 200 || !contentType.startsWith('image/')) {
    return null;
  }
  return response.bodyBytes;
}

Future<File> _saveToDisk(int id, List<int> imageBytes) async {
  final file = await _fileFor(id);
  final partial = File('${file.path}.part');

  // Write then rename, so a half-written file is never used.
  await partial.writeAsBytes(imageBytes, flush: true);
  return partial.rename(file.path);
}

Future<void> deleteResourceImage(int id) async {
  final file = await _fileFor(id);
  if (await file.exists()) await file.delete();
}
