import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/data/book_index.dart';
import 'package:recetarios/data/models.dart';

void main() {
  test('book index: walk order and depths', () async {
    final chapters = <String?, List<ItemSummary>>{
      null: [ItemSummary(id: 'setas', title: 'Setas'), ItemSummary(id: 'postres', title: 'Postres')],
      'setas': [ItemSummary(id: 'boletus', title: 'Boletus')],
      'boletus': [ItemSummary(id: 'secos', title: 'Boletus secos')],
    };
    final recipes = <String, List<ItemSummary>>{
      'setas': [ItemSummary(id: 'r1', title: 'Setas al ajillo')],
      'boletus': [ItemSummary(id: 'r2', title: 'Boletus a la plancha')],
      'secos': [ItemSummary(id: 'r3', title: 'Caldo de boletus')],
      'postres': [ItemSummary(id: 'r4', title: 'Flan'), ItemSummary(id: 'r5', title: 'Natillas')],
    };

    final index = await buildBookIndex(
      'b1',
      listChapters: (bookId, parentId) async => chapters[parentId] ?? [],
      listRecipes: (chapterId) async => recipes[chapterId] ?? [],
    );

    expect(
      index.map((e) => '${e.depth}:${e.isChapter ? 'C' : 'R'}:${e.title}:${e.chapterId}'),
      [
        '0:C:Setas:setas',
        '1:C:Boletus:boletus',
        '2:C:Boletus secos:secos',
        '3:R:Caldo de boletus:secos',
        '2:R:Boletus a la plancha:boletus',
        '1:R:Setas al ajillo:setas',
        '0:C:Postres:postres',
        '1:R:Flan:postres',
        '1:R:Natillas:postres',
      ],
    );

    // The synchronous walk the book page uses gives the same result.
    expect(
      walkBookIndex(
        chaptersOf: (parentId) => chapters[parentId] ?? [],
        recipesOf: (chapterId) => recipes[chapterId] ?? [],
      ).map((e) => '${e.depth}:${e.title}'),
      index.map((e) => '${e.depth}:${e.title}'),
    );

    final empty = await buildBookIndex(
      'b2',
      listChapters: (bookId, parentId) async => [],
      listRecipes: (chapterId) async => [],
    );
    expect(empty, isEmpty);
  });
}
