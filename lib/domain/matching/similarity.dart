import 'dart:math' as math;

/// Podobieństwo Jaro-Winklera w zakresie 0..1.
///
/// Dobrze znosi drobne błędy rozpoznawania mowy w nazwiskach
/// (np. "kowalsk" i "kowalks").
double jaroWinkler(String a, String b) {
  if (a == b) return 1;
  if (a.isEmpty || b.isEmpty) return 0;

  final matchDistance = math.max(0, math.max(a.length, b.length) ~/ 2 - 1);
  final aMatches = List<bool>.filled(a.length, false);
  final bMatches = List<bool>.filled(b.length, false);

  var matches = 0;
  for (var i = 0; i < a.length; i++) {
    final start = math.max(0, i - matchDistance);
    final end = math.min(i + matchDistance + 1, b.length);
    for (var j = start; j < end; j++) {
      if (bMatches[j] || a[i] != b[j]) continue;
      aMatches[i] = true;
      bMatches[j] = true;
      matches++;
      break;
    }
  }
  if (matches == 0) return 0;

  var transpositions = 0;
  var k = 0;
  for (var i = 0; i < a.length; i++) {
    if (!aMatches[i]) continue;
    while (!bMatches[k]) {
      k++;
    }
    if (a[i] != b[k]) transpositions++;
    k++;
  }

  final m = matches.toDouble();
  final jaro = (m / a.length + m / b.length + (m - transpositions / 2) / m) / 3;

  var prefix = 0;
  for (var i = 0; i < math.min(4, math.min(a.length, b.length)); i++) {
    if (a[i] != b[i]) break;
    prefix++;
  }
  return jaro + prefix * 0.1 * (1 - jaro);
}
