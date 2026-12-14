/// Lenient readers for backend JSON: Laravel may send numbers as strings,
/// booleans as 0/1 and missing keys as null.
typedef Json = Map<String, dynamic>;

int asInt(Object? v, [int fallback = 0]) => switch (v) {
      int i => i,
      num n => n.toInt(),
      String s => int.tryParse(s) ?? double.tryParse(s)?.toInt() ?? fallback,
      bool b => b ? 1 : 0,
      _ => fallback,
    };

int? asIntOrNull(Object? v) => v == null ? null : asInt(v);

double asDouble(Object? v, [double fallback = 0]) => switch (v) {
      num n => n.toDouble(),
      String s => double.tryParse(s) ?? fallback,
      _ => fallback,
    };

double? asDoubleOrNull(Object? v) => v == null ? null : asDouble(v);

bool asBool(Object? v) => switch (v) {
      bool b => b,
      num n => n != 0,
      String s => s == '1' || s.toLowerCase() == 'true',
      _ => false,
    };

String? asStringOrNull(Object? v) {
  if (v == null) return null;
  final s = v.toString().trim();
  return s.isEmpty ? null : s;
}

String asString(Object? v, [String fallback = '']) => asStringOrNull(v) ?? fallback;

Json asMap(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};

List<Json> asMapList(Object? v) {
  if (v is List) return v.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
  // Laravel collections keyed by id serialise as objects.
  if (v is Map) return v.values.whereType<Map>().map((m) => m.cast<String, dynamic>()).toList();
  return const [];
}

List<String> asStringList(Object? v) =>
    v is List ? v.map(asStringOrNull).whereType<String>().toList() : const [];
