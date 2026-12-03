import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class ReceiptOcrService {
  final TextRecognizer _textRecognizer = TextRecognizer(
    script: TextRecognitionScript.latin,
  );

  /// Extract text from a receipt image.
  Future<String> recognizeText(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);

      final recognizedText = await _textRecognizer.processImage(inputImage);

      return recognizedText.text;
    } catch (error) {
      throw Exception('Could not read receipt text: $error');
    }
  }

  /// Attempt to identify the receipt's final total.
  double? extractTotalAmount(String text) {
    final lines = text.split('\n');

    final totalLabels = [
      RegExp(r'grand\s*total', caseSensitive: false),
      RegExp(r'net\s*total', caseSensitive: false),
      RegExp(r'amount\s*due', caseSensitive: false),
      RegExp(r'balance\s*due', caseSensitive: false),
      RegExp(r'total\s*due', caseSensitive: false),
      RegExp(r'total\s*amount', caseSensitive: false),
      RegExp(r'\btotal\b', caseSensitive: false),
    ];

    for (final label in totalLabels) {
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];

        // Ignore subtotal lines.
        if (RegExp(r'\bsub\s*total\b', caseSensitive: false).hasMatch(line)) {
          continue;
        }

        final match = label.firstMatch(line);

        if (match == null) continue;

        // First look for an amount after the total label.
        final textAfterLabel = line.substring(match.end);
        final amount = _findAmount(textAfterLabel);

        if (amount != null && amount > 0) {
          return amount;
        }

        // Some receipts print the amount on the next line.
        if (i + 1 < lines.length) {
          final nextLineAmount = _findAmount(lines[i + 1]);

          if (nextLineAmount != null && nextLineAmount > 0) {
            return nextLineAmount;
          }
        }
      }
    }

    return null;
  }

  /// Find the first monetary amount in a text line.
  double? _findAmount(String text) {
    final amountPattern = RegExp(
      r'(?<!\d)(?:LKR\s*|Rs\.?\s*)?'
      r'(\d{1,3}(?:,\d{3})+(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)'
      r'(?!\d)',
      caseSensitive: false,
    );

    final matches = amountPattern.allMatches(text);

    if (matches.isEmpty) return null;

    final value = matches.first.group(1);

    if (value == null) return null;

    return double.tryParse(value.replaceAll(',', ''));
  }

  /// Release text recognizer resources.
  Future<void> dispose() async {
    await _textRecognizer.close();
  }
}
