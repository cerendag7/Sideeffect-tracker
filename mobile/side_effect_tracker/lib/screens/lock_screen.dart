import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/app_lock.dart';

/// Shown instead of the app while it is locked. Asks the phone for the fingerprint
/// right away; the button asks again if the user cancelled.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _unlock());
  }

  Future<void> _unlock() async {
    final ok = await appLock.unlock(); // On success the app opens by itself.
    if (!ok && mounted) setState(() => _failed = true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 64, color: colors.primary),
              const SizedBox(height: 16),
              Text('SideTrace is locked', style: textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                _failed
                    ? 'The check was not passed. Try again.'
                    : 'Use your fingerprint or screen lock to open it.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('unlockButton'),
                onPressed: _unlock,
                icon: const Icon(Icons.fingerprint),
                label: const Text('Unlock'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
