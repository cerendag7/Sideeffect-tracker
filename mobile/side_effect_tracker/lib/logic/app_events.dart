import 'package:flutter/foundation.dart';

/// Goes up by one each time a diary note is saved. The live report listens to it
/// and checks the note by itself (if "check automatically" is on in Settings).
final ValueNotifier<int> noteSavedSignal = ValueNotifier<int>(0);

/// A screen can ask the bottom menu to open a tab (0 Medicines, 1 Diary, 2 Report, 3 Insights).
/// HomeShell reads the value and sets it back to null.
final ValueNotifier<int?> openTabRequest = ValueNotifier<int?>(null);
