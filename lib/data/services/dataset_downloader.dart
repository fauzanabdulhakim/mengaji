import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

typedef DownloadProgress = void Function(int received, int? total);

class DatasetDownloader {
  final http.Client _client;
  DatasetDownloader({http.Client? client}) : _client = client ?? http.Client();

  Future<File> downloadToFile({
    required Uri url,
    required File outFile,
    DownloadProgress? onProgress,
  }) async {
    outFile.createSync(recursive: true);
    final req = http.Request('GET', url);
    final res = await _client.send(req);
    if (res.statusCode != 200) {
      throw HttpException('Failed to download ${url.toString()} [${res.statusCode}]');
    }
    final sink = outFile.openWrite();
    int received = 0;
    final total = res.contentLength;
    await for (final chunk in res.stream) {
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, total);
    }
    await sink.flush();
    await sink.close();
    return outFile;
  }

  Future<String> computeSha256(File file) async {
    final bytes = await file.readAsBytes();
    return sha256.convert(bytes).toString();
  }

  void close() {
    _client.close();
  }
}
