import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/main.dart';

void main() {
  testWidgets('Like adds the current pair to favorites', (tester) async {
    await tester.pumpWidget(const MyApp());

    // Başlangıçta favori yok.
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);

    // Like -> kalp dolar.
    await tester.tap(find.text('Like'));
    await tester.pump();
    expect(find.byIcon(Icons.favorite_border), findsNothing);

    // Favorites sayfasında 1 favori görünür.
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.text('You have 1 favorites:'), findsOneWidget);
  });
}
