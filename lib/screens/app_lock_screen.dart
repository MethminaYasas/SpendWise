import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_lock_service.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final TextEditingController _pinController = TextEditingController();

  bool _isChecking = false;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAuthenticationOptions();
  }

  Future<void> _loadAuthenticationOptions() async {
    final service = AppLockService.instance;

    final enabled = await service.isBiometricEnabled();
    final available = await service.isBiometricAvailable();

    if (!mounted) return;

    setState(() {
      _biometricEnabled = enabled;
      _biometricAvailable = available;
    });

    if (enabled && available) {
      await _unlockWithBiometric();
    }
  }

  Future<void> _unlockWithPin() async {
    if (_pinController.text.length != 6) {
      setState(() {
        _errorMessage = 'Enter your six-digit PIN.';
      });
      return;
    }

    setState(() {
      _isChecking = true;
      _errorMessage = null;
    });

    try {
      final correct = await AppLockService.instance.verifyPin(
        _pinController.text,
      );

      if (!mounted) return;

      if (correct) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _errorMessage = 'Incorrect PIN. Please try again.';
          _pinController.clear();
        });
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Could not verify PIN. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  Future<void> _unlockWithBiometric() async {
    if (_isChecking) return;

    setState(() {
      _isChecking = true;
      _errorMessage = null;
    });

    try {
      final authenticated = await AppLockService.instance
          .authenticateBiometric();

      if (!mounted) return;

      if (authenticated) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _errorMessage =
              'Biometric authentication was not successful. '
              'You can use your PIN instead.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isChecking = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF176B55);

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.account_balance_wallet,
                    size: 75,
                    color: primaryColor,
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'SpendWise',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Your finances are protected',
                    style: TextStyle(color: Colors.grey, fontSize: 15),
                  ),

                  const SizedBox(height: 40),

                  const Text(
                    'Enter your PIN to unlock',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),

                  const SizedBox(height: 20),

                  TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      hintText: '6-digit PIN',
                      counterText: '',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _unlockWithPin(),
                  ),

                  if (_errorMessage != null) ...[
                    const SizedBox(height: 12),

                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ],

                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isChecking ? null : _unlockWithPin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isChecking
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Unlock'),
                    ),
                  ),

                  if (_biometricEnabled && _biometricAvailable) ...[
                    const SizedBox(height: 18),

                    TextButton.icon(
                      onPressed: _isChecking ? null : _unlockWithBiometric,
                      icon: const Icon(Icons.fingerprint, size: 28),
                      label: const Text('Unlock with biometrics'),
                      style: TextButton.styleFrom(
                        foregroundColor: primaryColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
