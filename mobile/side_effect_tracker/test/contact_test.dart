import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:side_effect_tracker/data/user_data.dart';
import 'package:side_effect_tracker/logic/contact_message.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/profile_screen.dart';
import 'package:side_effect_tracker/widgets/tell_contact_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    appProfile.resetInMemory();
    await appProfile.load();
  });

  test('Phone numbers are cleaned and checked', () {
    expect(cleanPhone('0532 000 00 00'), '05320000000');
    expect(cleanPhone(' +90 (532) 000-00-00 '), '+905320000000');
    expect(isValidPhone('0532 000 00 00'), isTrue);
    expect(isValidPhone('123'), isFalse);
    expect(isValidPhone(''), isFalse);
  });

  test('The emergency text has the name and the symptoms', () {
    final text = emergencyText(userName: 'Arif', symptoms: ['Anaphylaxis']);
    expect(text, contains("I'm Arif"));
    expect(text, contains('Anaphylaxis'));
    expect(text, contains('112'));
    expect(emergencyText(userName: '').startsWith('SideTrace: I may'), isTrue);
  });

  test('The sms link has the number and the text with %20 (no plus signs)', () {
    final uri = smsUri('0532 000 00 00', 'I need help');
    expect(uri.scheme, 'sms');
    expect(uri.toString(), 'sms:05320000000?body=I%20need%20help');
  });

  test('Profile: lists are split, and old save() calls keep the contact', () async {
    expect(UserProfile.splitList('penicillin, aspirin;\n latex ,'),
        ['penicillin', 'aspirin', 'latex']);

    await appProfile.save(
      name: 'Arif',
      ageGroup: '18-40',
      allergies: 'penicillin',
      conditions: 'asthma, pregnant',
      contactName: 'Ayse',
      contactPhone: '0532 000 00 00',
    );
    expect(appProfile.allergyList, ['penicillin']);
    expect(appProfile.conditionList, ['asthma', 'pregnant']);

    // An older call without the new fields must not erase them.
    await appProfile.save(name: 'Arif', ageGroup: '18-40', allergies: '');
    expect(appProfile.contactName, 'Ayse');
    expect(appProfile.contactPhone, '0532 000 00 00');

    // Saved on the phone: a new object reads the same values.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(UserProfile.contactPhoneKey), '0532 000 00 00');
  });

  test('Download my data includes the contact; delete clears it', () async {
    await appProfile.save(
      name: 'Arif',
      ageGroup: '',
      allergies: '',
      contactName: 'Ayse',
      contactPhone: '05320000000',
    );
    final json = jsonDecode(await UserData.exportJson()) as Map<String, dynamic>;
    final contact = (json['profile'] as Map)['emergencyContact'] as Map;
    expect(contact['name'], 'Ayse');
    expect(contact['phone'], '05320000000');

    await UserData.deleteAll();
    expect(appProfile.contactPhone, '');
    expect(appProfile.contactName, '');
  });

  testWidgets('Profile screen saves the contact and the conditions',
      (tester) async {
    // The screen got longer (pregnancy switches): use a tall test screen.
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
    await tester.pumpAndSettle();

    // The text fields have their own Scrollable: use the list (the first one).
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
        find.byKey(const Key('profileConditions')), 200,
        scrollable: list);
    await tester.enterText(
        find.byKey(const Key('profileConditions')), 'asthma');
    await tester.scrollUntilVisible(find.byKey(const Key('contactPhone')), 200,
        scrollable: list);
    await tester.enterText(find.byKey(const Key('contactName')), 'Ayse');
    await tester.enterText(
        find.byKey(const Key('contactPhone')), '0532 000 00 00');
    await tester.scrollUntilVisible(
        find.byKey(const Key('saveProfileButton')), 200,
        scrollable: list);
    await tester.tap(find.byKey(const Key('saveProfileButton')));
    await tester.pumpAndSettle();

    expect(appProfile.conditions, 'asthma');
    expect(appProfile.contactName, 'Ayse');
    expect(appProfile.contactPhone, '0532 000 00 00');
  });

  testWidgets('Tell my contact: no contact leads to the Profile screen',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TellContactButton())));
    expect(find.text('Add an emergency contact'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tellContactButton')));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('Tell my contact: with a contact the button shows the name',
      (tester) async {
    await appProfile.save(
      name: 'Arif',
      ageGroup: '',
      allergies: '',
      contactName: 'Ayse',
      contactPhone: '05320000000',
    );
    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: TellContactButton())));
    expect(find.text('Tell Ayse'), findsOneWidget);
  });
}
