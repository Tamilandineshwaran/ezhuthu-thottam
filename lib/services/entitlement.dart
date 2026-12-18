import 'package:flutter/foundation.dart';

/// Whether the child's garden is fully unlocked.
abstract class Entitlement implements Listenable {
  bool get unlocked;
}

/// The app is free and paid for by ads, so every letter is open.
class EverythingOpen extends ChangeNotifier implements Entitlement {
  @override
  bool get unlocked => true;
}
