/// Orders food search results by how well their names match the query.
///
/// Open Food Facts matches loosely ("chicken" also finds "Chick Peas"), and
/// its own order is by popularity, so the app re-ranks what comes back.
/// Ties keep the server's order.
List<T> rankByName<T>(
  List<T> items,
  String query,
  String Function(T item) nameOf,
) {
  final terms = _words(query);
  if (terms.isEmpty) return List<T>.of(items);
  final scored = [
    for (var i = 0; i < items.length; i++)
      (item: items[i], score: nameScore(nameOf(items[i]), terms), index: i),
  ];
  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0 ? byScore : a.index.compareTo(b.index);
  });
  return [for (final s in scored) s.item];
}

/// Higher is better. Each query word scores 3 when the name has it as a
/// whole word (singular or plural), 1 when a name word only starts with it
/// ("chick" → "chicken"), and nothing for a partial match the other way
/// ("chicken" ↛ "chick"). Names that start with the query score a bonus.
double nameScore(String name, List<String> terms) {
  final words = _words(name);
  if (words.isEmpty) return 0;
  var score = 0.0;
  for (final t in terms) {
    if (words.any((w) => w == t || _singular(w) == _singular(t))) {
      score += 3;
    } else if (words.any((w) => w.startsWith(t))) {
      score += 1;
    }
  }
  if (score > 0 && words.first == terms.first) score += 0.5;
  return score;
}

List<String> _words(String s) => s
    .toLowerCase()
    .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true))
    .where((w) => w.isNotEmpty)
    .toList();

String _singular(String w) {
  if (w.length > 4 && w.endsWith('es')) return w.substring(0, w.length - 2);
  if (w.length > 3 && w.endsWith('s')) return w.substring(0, w.length - 1);
  return w;
}
