import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:majra/services/link_info.dart' show requestHeaders;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Resource images on disk, one file per resource: images/<resourceId>.
final _directory = getApplicationSupportDirectory().then(
  (root) => Directory(p.join(root.path, 'images')).create(recursive: true),
);

/// Downloads in progress, so the same image is never fetched twice at once.
final _pending = <int, Future<File?>>{};

// Resolves the path; it doesn't imply the cached file exists.
Future<File> _fileFor(int id) async {
  return File(p.join((await _directory).path, '$id'));
}

/// The local copy, downloaded first if missing. Null if it can't be fetched.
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

    final optimizedBytes = await _compressForStorage(imageBytes);
    return await _saveToDisk(id, optimizedBytes);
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

const _minimumBytesToCompress = 128 * 1024;

Future<Uint8List> _compressForStorage(List<int> bytes) {
  final imageBytes = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  if (imageBytes.lengthInBytes <= _minimumBytesToCompress) {
    return Future.value(imageBytes);
  }
  return Isolate.run(() => _compressImageBytes(imageBytes));
}

// NOTE: try this if performance becomes an issue:
// https://pub.dev/packages/flutter_caesium_ffi/
Uint8List _compressImageBytes(Uint8List bytes) {
  try {
    final decoder = img.findDecoderForData(bytes);
    if (decoder == null) return bytes;

    final info = decoder.startDecode(bytes);
    if (info == null || info.numFrames != 1) return bytes;

    final decoded = decoder.decode(bytes, frame: 0);
    if (decoded == null) return bytes;

    final hasTransparency = decoded.any(
      (pixel) => pixel.a < pixel.maxChannelValue,
    );
    final compressed = img.encodeWebP(
      decoded,
      lossless: hasTransparency,
      quality: 82,
      alphaQuality: 100,
    );

    return compressed.length < bytes.length ? compressed : bytes;
  } catch (_) {
    return bytes;
  }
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

/// Replaces any cached image for [id] when the image URL changes.
Future<void> syncResourceImage(
  int id, {
  required String? previousUrl,
  required String? nextUrl,
}) async {
  if (nextUrl == previousUrl) return;
  try {
    await deleteResourceImage(id);
  } catch (_) {
    // A stale image can be cleaned up later.
  }
  if (nextUrl != null) unawaited(resourceImage(id, nextUrl));
}
