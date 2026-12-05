String normalizeLocationName(String raw) {
  var result = raw.trim();
  final lower = result.toLowerCase();
  if (lower.startsWith('kota ')) {
    result = result.substring(5).trim();
  } else if (lower.startsWith('kab. ')) {
    result = result.substring(5).trim();
  }
  return result;
}
