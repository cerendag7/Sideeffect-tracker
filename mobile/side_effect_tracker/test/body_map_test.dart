import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/logic/body_map.dart';
import 'package:side_effect_tracker/screens/body_map_screen.dart';
import 'package:side_effect_tracker/screens/daily_diary_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Sentences use words the symptom finder understands', () {
    expect(bodySentence(BodyPart.head, Sensation.pain), 'I have a headache.');
    expect(bodySentence(BodyPart.chest, Sensation.pain), 'I have chest pain.');
    expect(bodySentence(BodyPart.leftArm, Sensation.rash),
        'I have a rash on my left arm.');
    expect(bodySentence(BodyPart.stomach, Sensation.swelling),
        'I have swelling in my stomach.');
    expect(bodySentence(BodyPart.rightLeg, Sensation.numbness),
        'I feel numbness in my right leg.');
    expect(bodySentence(BodyPart.wholeBody, Sensation.itching),
        'I have itching all over my body.');
    expect(bodySentence(BodyPart.wholeBody, Sensation.pain),
        'I have pain all over my body.');
  });

  test('Every part and feeling gives a sentence', () {
    for (final part in BodyPart.values) {
      for (final sensation in Sensation.values) {
        expect(bodySentence(part, sensation), endsWith('.'));
      }
    }
  });

  testWidgets('Body map: the button is off until a place and a feeling are chosen',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: BodyMapScreen()));

    FilledButton button() =>
        tester.widget<FilledButton>(find.byKey(const Key('bodyMapAdd')));
    expect(button().onPressed, isNull);

    await tester.tap(find.byKey(const Key('bodyPart_chest')));
    await tester.pump();
    expect(button().onPressed, isNull);

    await tester.tap(find.byKey(const Key('sensation_pain')));
    await tester.pump();
    expect(button().onPressed, isNotNull);
    expect(find.textContaining('I have chest pain.'), findsOneWidget);
  });

  testWidgets('Diary: the body map adds its sentence to the note', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: DailyDiaryScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('bodyMapButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bodyPart_head')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('sensation_pain')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('bodyMapAdd')));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byKey(const Key('diaryInput')));
    expect(field.controller!.text, 'I have a headache.');
  });
}
