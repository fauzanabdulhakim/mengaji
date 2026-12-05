import 'dart:convert';

class DatasetManifest {
  final String version;
  final List<DatasetPackage> packages;
  DatasetManifest({required this.version, required this.packages});

  factory DatasetManifest.fromJson(String source) {
    final map = json.decode(source) as Map<String, dynamic>;
    final version = (map['version'] as String?) ?? '';
    final pkgs = (map['packages'] as List<dynamic>? ?? [])
        .map((e) => DatasetPackage.fromMap(e as Map<String, dynamic>))
        .toList();
    return DatasetManifest(version: version, packages: pkgs);
  }
}

class DatasetPackage {
  final String id;
  final String label;
  final int sizeBytes;
  final String sha256;
  final String url;
  DatasetPackage({
    required this.id,
    required this.label,
    required this.sizeBytes,
    required this.sha256,
    required this.url,
  });

  factory DatasetPackage.fromMap(Map<String, dynamic> map) {
    return DatasetPackage(
      id: map['id'] as String,
      label: map['label'] as String? ?? map['id'] as String,
      sizeBytes: (map['size_bytes'] as num? ?? 0).toInt(),
      sha256: map['sha256'] as String? ?? '',
      url: map['url'] as String,
    );
  }
}
