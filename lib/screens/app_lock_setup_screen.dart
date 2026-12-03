import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_lock_service.dart';

class AppLockSetupScreen extends StatefulWidget {
  const AppLockSetupScreen({super.key});

  @override
  State<AppLockSetupScreen> createState() => _AppLockSetupScreenState();
}

class _AppLockSetupScreenState extends State<AppLockSetupScreen> {
  final TextEditingController _pinController = TextEditingController();

  final TextEditingController _confirmPinController = TextEditingController();

  bool _biometricAvailable = false;
  bool _enableBiometric = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _checkBiometricAvailability();
  }

  Future<void> _checkBiometricAvailability() async {
    final available = await AppLockService.instance.isBiometricAvailable();

    if (!mounted) return;

    setState(() {
      _biometricAvailable = available;
    });
  }

  Future<void> _savePin() async {
    final pin = _pinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    if (pin.length != 6) {
      _showMessage('Please enter a six-digit PIN.');
      return;
    }

    if (pin != confirmPin) {
      _showMessage('The PINs do not match.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await AppLockService.instance.savePin(pin);

      await AppLockService.instance.setBiometricEnabled(_enableBiometric);

      await AppLockService.instance.setLockEnabled(true);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('App Lock enabled successfully!')),
      );

      Navigator.pop(context, true);
    } catch (error) {
      _showMessage('Could not enable App Lock: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF176B55);

    return Scaffold(
      appBar: AppBar(title: const Text('Set Up App Lock')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 25),

              const Icon(Icons.lock_outline, size: 75, color: primaryColor),

              const SizedBox(height: 20),

              const Text(
                'Protect Your Finances',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 10),

              const Text(
                'Create a six-digit PIN to protect your '
                'SpendWise transactions and financial information.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),

              const SizedBox(height: 35),

              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Create 6-digit PIN',
                  prefixIcon: Icon(Icons.password),
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),

              const SizedBox(height: 20),

              TextField(
                controller: _confirmPinController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Confirm 6-digit PIN',
                  prefixIcon: Icon(Icons.lock),
                  border: OutlineInputBorder(),
                  counterText: '',
                ),
              ),

              if (_biometricAvailable) ...[
                const SizedBox(height: 20),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(
                    Icons.fingerprint,
                    color: primaryColor,
                    size: 30,
                  ),
                  title: const Text('Enable biometric unlock'),
                  subtitle: const Text('Use your fingerprint or Face ID.'),
                  value: _enableBiometric,
                  activeThumbColor: primaryColor,
                  onChanged: (value) {
                    setState(() {
                      _enableBiometric = value;
                    });
                  },
                ),
              ],

              const SizedBox(height: 30),

              ElevatedButton(
                onPressed: _isSaving ? null : _savePin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Enable App Lock',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
