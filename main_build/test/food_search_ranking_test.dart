import 'package:flutter_test/flutter_test.dart';
import 'package:main_build/data/food_search_ranking.dart';

void main() {
  List<String> rank(List<String> names, String query) =>
      rankByName(names, query, (String n) => n);

  test('whole-word matches beat loose ones like chickpeas for "chicken"', () {
    final ranked = rank([
      'Houmous',
      'Chick Peas Garbanzos',
      'Organic Chicken Stock Cubes',
      'Honey Mustard Sauce',
      'Grilled chicken breast',
    ], 'chicken');
    expect(ranked.take(2), [
      'Organic Chicken Stock Cubes',
      'Grilled chicken breast',
    ]);
  });

  test('plurals match, every query word counts, and the name start wins '
      'ties', () {
    expect(
      rank(['Egg noodles', 'Scrambled eggs'], 'eggs').first,
      'Egg noodles',
    );
    expect(
      rank(['Chicken soup', 'Chicken breast fillet'], 'chicken breast').first,
      'Chicken breast fillet',
    );
    expect(
      rank(['Spicy chicken', 'Chicken wings'], 'chicken').first,
      'Chicken wings',
    );
  });

  test('a typed prefix still finds the full word', () {
    expect(rank(['Rice cakes', 'Chicken wrap'], 'chick').first, 'Chicken wrap');
  });

  test('keeps the server order when nothing matches better', () {
    expect(rank(['B', 'A', 'C'], 'zzz'), ['B', 'A', 'C']);
    expect(rank(['B', 'A'], ''), ['B', 'A']);
  });
}
