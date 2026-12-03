import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/transaction_model.dart';
import '../services/receipt_ocr_service.dart';
import '../widgets/receipt_result_form.dart';

class ReceiptScannerScreen extends StatefulWidget {
  final Future<void> Function(TransactionModel) onSave;

  const ReceiptScannerScreen({super.key, required this.onSave});

  @override
  State<ReceiptScannerScreen> createState() => _ReceiptScannerScreenState();
}

class _ReceiptScannerScreenState extends State<ReceiptScannerScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  final ReceiptOcrService _ocrService = ReceiptOcrService();

  File? _selectedImage;
  String _recognizedText = '';

  bool _isProcessing = false;
  bool _isShowingForm = false;

  // --------------------------------------------------
  // SELECT RECEIPT IMAGE
  // --------------------------------------------------

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        imageQuality: 90,
      );

      if (image == null || !mounted) return;

      setState(() {
        _selectedImage = File(image.path);
        _recognizedText = '';
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not select image: $error')));
    }
  }

  // --------------------------------------------------
  // SCAN RECEIPT
  // --------------------------------------------------

  Future<void> _scanReceipt() async {
    if (_selectedImage == null) return;

    setState(() {
      _isProcessing = true;
      _recognizedText = '';
    });

    try {
      final result = await _ocrService.recognizeText(_selectedImage!.path);

      if (!mounted) return;

      setState(() {
        _recognizedText = result;
      });

      if (result.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No text found. Try another receipt photo.'),
          ),
        );
        return;
      }

      await _showResultForm(result);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Receipt scanning failed: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // CLEAN RECEIPT TEXT
  // --------------------------------------------------

  List<String> _getLines(String text) {
    return text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  // --------------------------------------------------
  // EXTRACT MONEY VALUES
  // --------------------------------------------------

  double? _parseMoney(String value) {
    final cleaned = value.replaceAll(',', '').replaceAll(' ', '').trim();

    final amount = double.tryParse(cleaned);

    if (amount == null || amount <= 0) {
      return null;
    }

    return amount;
  }

  List<double> _extractNumbers(String text) {
    final pattern = RegExp(
      r'(?<![0-9])([0-9][0-9,]*(?:\.[0-9]{1,2})?)(?![0-9])',
    );

    final matches = pattern.allMatches(text);

    return matches
        .map((match) => _parseMoney(match.group(1)!))
        .whereType<double>()
        .toList();
  }

  // --------------------------------------------------
  // DETECT TOTAL AMOUNT
  // --------------------------------------------------

  double _extractAmount(String text) {
    final lines = _getLines(text);

    // Strong total labels have priority.
    final strongLabels = RegExp(
      r'GRAND\s*TOTAL|NET\s*TOTAL|AMOUNT\s*DUE|'
      r'BALANCE\s*DUE|TOTAL\s*PAYABLE|PAYABLE\s*AMOUNT',
      caseSensitive: false,
    );

    for (int i = lines.length - 1; i >= 0; i--) {
      if (!strongLabels.hasMatch(lines[i])) continue;

      // The amount may be on the same line.
      final sameLineNumbers = _extractNumbers(lines[i]);

      if (sameLineNumbers.isNotEmpty) {
        return sameLineNumbers.last;
      }

      // Some receipts print the amount on the next line.
      if (i + 1 < lines.length) {
        final nextLineNumbers = _extractNumbers(lines[i + 1]);

        if (nextLineNumbers.isNotEmpty) {
          return nextLineNumbers.last;
        }
      }
    }

    // Check ordinary TOTAL labels after strong labels.
    final totalLabel = RegExp(
      r'(?<!SUB\s)(?<!SUB)TOTAL(?!\s*(?:ITEMS|QTY|QUANTITY))',
      caseSensitive: false,
    );

    for (int i = lines.length - 1; i >= 0; i--) {
      if (!totalLabel.hasMatch(lines[i])) continue;

      final numbers = _extractNumbers(lines[i]);

      if (numbers.isNotEmpty) {
        return numbers.last;
      }

      if (i + 1 < lines.length) {
        final nextNumbers = _extractNumbers(lines[i + 1]);

        if (nextNumbers.isNotEmpty) {
          return nextNumbers.last;
        }
      }
    }

    // Look for currency-marked values.
    final currencyPattern = RegExp(
      r'(?:LKR|RS\.?|රු)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)',
      caseSensitive: false,
    );

    final currencyMatches = currencyPattern.allMatches(text).toList();

    if (currencyMatches.isNotEmpty) {
      final amount = _parseMoney(currencyMatches.last.group(1)!);

      if (amount != null) return amount;
    }

    // Final fallback: last decimal value.
    final decimalPattern = RegExp(
      r'(?<![0-9])([0-9][0-9,]*\.[0-9]{2})(?![0-9])',
    );

    final decimalMatches = decimalPattern.allMatches(text).toList();

    if (decimalMatches.isNotEmpty) {
      final amount = _parseMoney(decimalMatches.last.group(1)!);

      if (amount != null) return amount;
    }

    return 0;
  }

  // --------------------------------------------------
  // DETECT RECEIPT DATE
  // --------------------------------------------------

  DateTime? _extractDate(String text) {
    final lines = _getLines(text);

    final datePattern = RegExp(
      r'(?<!\d)(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)'
      r'|'
      r'(?<!\d)(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})(?!\d)',
    );

    for (final line in lines) {
      final match = datePattern.firstMatch(line);

      if (match == null) continue;

      int year;
      int month;
      int day;

      if (match.group(1) != null) {
        // YYYY-MM-DD
        year = int.parse(match.group(1)!);
        month = int.parse(match.group(2)!);
        day = int.parse(match.group(3)!);
      } else {
        // DD/MM/YYYY or DD-MM-YYYY
        day = int.parse(match.group(4)!);
        month = int.parse(match.group(5)!);
        year = int.parse(match.group(6)!);

        if (year < 100) {
          year += year >= 70 ? 1900 : 2000;
        }
      }

      final now = DateTime.now();

      if (year < 2000 || year > now.year) continue;

      try {
        final date = DateTime(year, month, day);

        // Reject invalid dates such as 32/13/2026.
        if (date.year != year || date.month != month || date.day != day) {
          continue;
        }

        // Avoid accepting a future receipt date.
        if (date.isAfter(now)) continue;

        return date;
      } catch (_) {
        continue;
      }
    }

    return null;
  }

  // --------------------------------------------------
  // DETECT SHOP NAME
  // --------------------------------------------------

  String _extractTitle(String text) {
    final lines = _getLines(text);

    final ignoredWords = [
      'receipt',
      'invoice',
      'tax invoice',
      'cash bill',
      'customer copy',
      'merchant copy',
      'thank you',
      'welcome',
      'tel:',
      'telephone',
      'phone:',
      'mobile:',
      'address:',
      'vat registration',
      'date:',
      'time:',
    ];

    for (final line in lines.take(12)) {
      final value = line.trim();
      final upper = value.toUpperCase();

      if (value.length < 3) continue;

      if (RegExp(r'^[0-9\s.,:/\-+]+$').hasMatch(value)) {
        continue;
      }

      if (RegExp(r'^[0-9]{7,}$').hasMatch(value.replaceAll(' ', ''))) {
        continue;
      }

      if (ignoredWords.any((word) => upper.contains(word.toUpperCase()))) {
        continue;
      }

      if (RegExp(
        r'^(DATE|TIME|CASHIER|INVOICE NO|BILL NO|ORDER NO)',
        caseSensitive: false,
      ).hasMatch(value)) {
        continue;
      }

      if (RegExp(r'^[0-9]{1,2}[-/.][0-9]{1,2}[-/.][0-9]{2,4}$')
          .hasMatch(value)) {
        continue;
      }

      return value.length > 40 ? value.substring(0, 40) : value;
    }

    return 'Receipt Expense';
  }

  // --------------------------------------------------
  // SUGGEST EXPENSE CATEGORY
  // --------------------------------------------------

  String _suggestCategory(String text) {
    final value = text.toLowerCase();

    if (RegExp(
      r'restaurant|food|cafe|bakery|grocery|rice|pizza|'
      r'kottu|hotel|supermarket',
    ).hasMatch(value)) {
      return 'Food';
    }

    if (RegExp(
      r'fuel|petrol|diesel|uber|pickme|taxi|bus|train|'
      r'parking|transport',
    ).hasMatch(value)) {
      return 'Transport';
    }

    if (RegExp(r'pharmacy|hospital|medical|clinic|medicine|doctor')
        .hasMatch(value)) {
      return 'Health';
    }

    if (RegExp(r'electricity|water bill|telephone|internet|utility')
        .hasMatch(value)) {
      return 'Bills';
    }

    if (RegExp(r'cinema|movie|game|music|entertainment').hasMatch(value)) {
      return 'Entertainment';
    }

    if (RegExp(r'bookshop|book store|school|tuition|education')
        .hasMatch(value)) {
      return 'Education';
    }

    if (RegExp(
      r'shopping|clothing|fashion|garment|'
      r'shoes|supermarket|mall',
    ).hasMatch(value)) {
      return 'Shopping';
    }

    return 'Other';
  }

  // --------------------------------------------------
  // SHOW CONFIRMATION FORM
  // --------------------------------------------------

  Future<void> _showResultForm(String text) async {
    if (!mounted || _isShowingForm) return;

    _isShowingForm = true;

    final suggestedAmount = _extractAmount(text);
    final suggestedTitle = _extractTitle(text);
    final suggestedCategory = _suggestCategory(text);

    final suggestedDate = _extractDate(text) ?? DateTime.now();

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return ReceiptResultForm(
            initialTitle: suggestedTitle,
            initialAmount: suggestedAmount,
            initialCategory: suggestedCategory,
            initialDate: suggestedDate,
            onSave: (title, amount, category, date) async {
              final transaction = TransactionModel(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                title: title,
                category: category,
                amount: amount,
                date: date,
                type: TransactionType.expense,
              );

              await widget.onSave(transaction);
            },
          );
        },
      );
    } finally {
      _isShowingForm = false;
    }
  }

  // --------------------------------------------------
  // CLEAR SELECTED RECEIPT
  // --------------------------------------------------

  void _clearReceipt() {
    setState(() {
      _selectedImage = null;
      _recognizedText = '';
    });
  }

  @override
  void dispose() {
    _ocrService.dispose();
    super.dispose();
  }

  // --------------------------------------------------
  // USER INTERFACE
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF176B55);

    return Scaffold(
      appBar: AppBar(title: const Text('Scan Receipt'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Scan your receipt',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            Text(
              'Take a picture or select a receipt from your gallery.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
            ),

            const SizedBox(height: 24),

            // Receipt image preview.
            Container(
              height: 300,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade300),
              ),
              clipBehavior: Clip.antiAlias,
              child: _selectedImage == null
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 75,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No receipt selected',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    )
                  : Image.file(_selectedImage!, fit: BoxFit.contain),
            ),

            const SizedBox(height: 20),

            // Camera and gallery buttons.
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Scan button.
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _selectedImage == null || _isProcessing
                    ? null
                    : _scanReceipt,
                icon: _isProcessing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.document_scanner_outlined),
                label: Text(_isProcessing ? 'Scanning...' : 'Scan Receipt'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade400,
                ),
              ),
            ),

            if (_selectedImage != null) ...[
              const SizedBox(height: 8),

              TextButton.icon(
                onPressed: _isProcessing ? null : _clearReceipt,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Remove receipt'),
              ),
            ],

            // Recognized receipt text.
            if (_recognizedText.isNotEmpty) ...[
              const SizedBox(height: 28),

              const Text(
                'Recognized Receipt Text',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 12),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: SelectableText(
                  _recognizedText,
                  style: const TextStyle(fontSize: 14, height: 1.6),
                ),
              ),
            ],

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
