import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../services/google_sheets_service.dart';
import '../services/csv_service.dart';
import '../services/app_lock_service.dart';

import 'app_lock_screen.dart';
import 'app_lock_setup_screen.dart';

class ProfileScreen extends StatefulWidget {
  final Future<void> Function()? onDataRestored;

  const ProfileScreen({super.key, this.onDataRestored});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _dailyReminderEnabled = false;
  bool _isLoading = true;
  bool _isCloudLoading = false;

  bool _appLockEnabled = false;
  bool _biometricEnabled = false;
  bool _biometricAvailable = false;
  bool _appLockLoading = true;

  DateTime? _lastBackupTime;

  @override
  void initState() {
    super.initState();

    _loadReminderStatus();
    _loadLastBackupTime();
    _loadAppLockStatus();
  }

  // --------------------------------------------------
  // APP LOCK
  // --------------------------------------------------

  Future<void> _loadAppLockStatus() async {
    try {
      final service = AppLockService.instance;

      final enabled = await service.isLockEnabled();
      final biometric = await service.isBiometricEnabled();
      final available = await service.isBiometricAvailable();

      if (!mounted) return;

      setState(() {
        _appLockEnabled = enabled;
        _biometricEnabled = biometric;
        _biometricAvailable = available;
        _appLockLoading = false;
      });
    } catch (error) {
      debugPrint('Could not load App Lock settings: $error');

      if (!mounted) return;

      setState(() {
        _appLockLoading = false;
      });
    }
  }

  // Enable or disable PIN protection.
  Future<void> _toggleAppLock(bool enabled) async {
    if (enabled) {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const AppLockSetupScreen()),
      );

      if (result == true) {
        await _loadAppLockStatus();
      }

      return;
    }

    final shouldDisable = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Disable App Lock?'),
          content: const Text(
            'You must authenticate before disabling App Lock.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    if (shouldDisable != true || !mounted) return;

    final authenticated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AppLockScreen()),
    );

    if (authenticated != true || !mounted) return;

    await AppLockService.instance.disableLock();

    if (!mounted) return;

    setState(() {
      _appLockEnabled = false;
      _biometricEnabled = false;
    });

    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('App Lock disabled.')));
  }

  // Enable or disable fingerprint / Face ID.
  Future<void> _toggleBiometric(bool enabled) async {
    try {
      await AppLockService.instance.setBiometricEnabled(enabled);

      if (!mounted) return;

      setState(() {
        _biometricEnabled = enabled;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled
                ? 'Biometric unlock enabled.'
                : 'Biometric unlock disabled.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Biometric setting failed: $error')),
      );
    }
  }

  // --------------------------------------------------
  // NOTIFICATIONS
  // --------------------------------------------------

  Future<void> _loadReminderStatus() async {
    final enabled = await NotificationService.instance
        .isDailyReminderScheduled();

    if (!mounted) return;

    setState(() {
      _dailyReminderEnabled = enabled;
      _isLoading = false;
    });
  }

  Future<void> _toggleDailyReminder(bool enabled) async {
    try {
      await NotificationService.instance.setDailyReminderEnabled(enabled);

      if (!mounted) return;

      setState(() {
        _dailyReminderEnabled = enabled;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled
                ? 'Daily reminder enabled for 8:00 PM!'
                : 'Daily reminder disabled.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Reminder error: $error')));
    }
  }

  Future<void> _testNotification() async {
    try {
      await NotificationService.instance.showTestNotification();

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Test notification sent!')));
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Notification failed: $error')));
    }
  }

  // --------------------------------------------------
  // GOOGLE SHEETS BACKUP
  // --------------------------------------------------

  Future<void> _loadLastBackupTime() async {
    try {
      final backupTime = await GoogleSheetsService.instance.getLastBackupTime();

      if (!mounted) return;

      setState(() {
        _lastBackupTime = backupTime;
      });
    } catch (error) {
      debugPrint('Could not load backup time: $error');
    }
  }

  String _formatBackupTime(DateTime dateTime) {
    final localTime = dateTime.toLocal();

    final day = localTime.day.toString().padLeft(2, '0');
    final month = localTime.month.toString().padLeft(2, '0');
    final year = localTime.year;

    final hour = localTime.hour.toString().padLeft(2, '0');
    final minute = localTime.minute.toString().padLeft(2, '0');

    return '$day/$month/$year at $hour:$minute';
  }

  Future<void> _backupData() async {
    setState(() {
      _isCloudLoading = true;
    });

    try {
      await GoogleSheetsService.instance.backup();
      await _loadLastBackupTime();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Backup completed successfully!')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Backup failed: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _isCloudLoading = false;
        });
      }
    }
  }

  Future<void> _restoreData() async {
    final shouldRestore = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Restore Data?'),
          content: const Text(
            'Your transactions and budgets from Google Sheets '
            'will be added to this device. Existing records with '
            'the same IDs will be updated.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF176B55),
                foregroundColor: Colors.white,
              ),
              child: const Text('Restore'),
            ),
          ],
        );
      },
    );

    if (shouldRestore != true || !mounted) return;

    setState(() {
      _isCloudLoading = true;
    });

    try {
      final restored = await GoogleSheetsService.instance.restore();

      await widget.onDataRestored?.call();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Restored ${restored['transactions']} transactions '
            'and ${restored['budgets']} budgets!',
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Restore failed: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _isCloudLoading = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // CSV BACKUP
  // --------------------------------------------------

  Future<void> _exportCsvData() async {
    setState(() {
      _isCloudLoading = true;
    });

    try {
      await CsvService.instance.exportBackup();

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('CSV export completed!')));
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('CSV export failed: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _isCloudLoading = false;
        });
      }
    }
  }

  Future<void> _importCsvData() async {
    final shouldImport = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Import CSV Backup?'),
          content: const Text(
            'Choose a SpendWise CSV backup file.\n\n'
            'New records will be added. Records with matching '
            'IDs will be updated. Existing records not included '
            'in the file will remain unchanged.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF176B55),
                foregroundColor: Colors.white,
              ),
              child: const Text('Choose CSV File'),
            ),
          ],
        );
      },
    );

    if (shouldImport != true || !mounted) return;

    setState(() {
      _isCloudLoading = true;
    });

    try {
      final imported = await CsvService.instance.importBackup();

      if (imported == null) return;

      await widget.onDataRestored?.call();

      if (!mounted) return;

      var cloudBackupSuccessful = true;

      try {
        await GoogleSheetsService.instance.backup();
        await _loadLastBackupTime();
      } catch (error) {
        cloudBackupSuccessful = false;
        debugPrint('Cloud backup after CSV import failed: $error');
      }

      if (!mounted) return;

      final message = cloudBackupSuccessful
          ? 'Imported ${imported['transactions']} transactions '
                'and ${imported['budgets']} budgets. '
                'Google Sheets backup updated!'
          : 'Imported ${imported['transactions']} transactions '
                'and ${imported['budgets']} budgets locally. '
                'Google Sheets backup failed.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('CSV import failed: $error'),
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCloudLoading = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // PROFILE UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF176B55);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 20),

        const CircleAvatar(
          radius: 42,
          backgroundColor: primaryColor,
          child: Icon(Icons.person, size: 45, color: Colors.white),
        ),

        const SizedBox(height: 15),

        const Center(
          child: Text(
            'SpendWise User',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
        ),

        const SizedBox(height: 30),

        // CURRENCY
        const ListTile(
          leading: Icon(Icons.currency_exchange),
          title: Text('Currency'),
          subtitle: Text('Sri Lankan Rupee (LKR)'),
        ),

        const Divider(),

        // APP LOCK
        const ListTile(
          leading: Icon(Icons.security),
          title: Text('App Lock'),
          subtitle: Text('Protect your financial information'),
        ),

        SwitchListTile(
          secondary: const Icon(Icons.lock_outline),
          title: const Text('PIN Protection'),
          subtitle: Text(
            _appLockEnabled
                ? 'Your app is protected'
                : 'Require a PIN when opening SpendWise',
          ),
          value: _appLockEnabled,
          onChanged: _appLockLoading ? null : _toggleAppLock,
          activeThumbColor: primaryColor,
        ),

        if (_appLockEnabled && _biometricAvailable)
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint),
            title: const Text('Biometric Unlock'),
            subtitle: const Text('Use fingerprint or Face ID'),
            value: _biometricEnabled,
            onChanged: _toggleBiometric,
            activeThumbColor: primaryColor,
          ),

        const Divider(),

        // NOTIFICATIONS
        const ListTile(
          leading: Icon(Icons.notifications_outlined),
          title: Text('Notifications'),
          subtitle: Text('Manage your notifications'),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: ElevatedButton.icon(
            onPressed: _testNotification,
            icon: const Icon(Icons.notifications_active),
            label: const Text('Test Notification'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),

        const Divider(),

        SwitchListTile(
          secondary: const Icon(Icons.alarm),
          title: const Text('Daily Expense Reminder'),
          subtitle: const Text('Get reminded every day at 8:00 PM'),
          value: _dailyReminderEnabled,
          onChanged: _isLoading ? null : _toggleDailyReminder,
          activeThumbColor: primaryColor,
        ),

        const Divider(),

        // GOOGLE SHEETS BACKUP
        const ListTile(
          leading: Icon(Icons.cloud_outlined),
          title: Text('Google Sheets Backup'),
          subtitle: Text('Back up and restore your transactions and budgets'),
        ),

        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: const Icon(Icons.cloud_done_outlined, color: primaryColor),
          title: const Text('Last Successful Backup'),
          subtitle: Text(
            _lastBackupTime == null
                ? 'No successful backup yet'
                : _formatBackupTime(_lastBackupTime!),
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: ElevatedButton.icon(
            onPressed: _isCloudLoading ? null : _backupData,
            icon: const Icon(Icons.cloud_upload_outlined),
            label: const Text('Backup to Google Sheets'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: OutlinedButton.icon(
            onPressed: _isCloudLoading ? null : _restoreData,
            icon: const Icon(Icons.cloud_download_outlined),
            label: const Text('Restore from Google Sheets'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),

        const Divider(),

        // CSV BACKUP
        const ListTile(
          leading: Icon(Icons.table_chart_outlined),
          title: Text('CSV Backup'),
          subtitle: Text('Export or import your transactions and budgets'),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: ElevatedButton.icon(
            onPressed: _isCloudLoading ? null : _exportCsvData,
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Export CSV Backup'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: OutlinedButton.icon(
            onPressed: _isCloudLoading ? null : _importCsvData,
            icon: const Icon(Icons.file_upload_outlined),
            label: const Text('Import CSV Backup'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),

        if (_isCloudLoading)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: CircularProgressIndicator(color: primaryColor),
            ),
          ),

        const Divider(),

        // ABOUT
        const ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('About SpendWise'),
          subtitle: Text('Personal Expense Tracker'),
        ),

        const Divider(),

        const ListTile(
          leading: Icon(Icons.security),
          title: Text('Privacy'),
          subtitle: Text('Your personal finance tracker'),
        ),
      ],
    );
  }
}
