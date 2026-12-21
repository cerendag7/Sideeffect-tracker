import 'package:flutter/foundation.dart';

/// Goes up by one each time a diary note is saved. The live report listens to it
/// and checks the note by itself (if "check automatically" is on in Settings).
final ValueNotifier<int> noteSavedSignal = ValueNotifier<int>(0);

/// Bottom menu tabs, left to right.
const int tabHome = 0;
const int tabMedicines = 1;
const int tabDiary = 2;
const int tabReport = 3;
const int tabInsights = 4;

/// A screen can ask the bottom menu to open a tab (see the tab numbers above).
/// HomeShell reads the value and sets it back to null.
final ValueNotifier<int?> openTabRequest = ValueNotifier<int?>(null);
