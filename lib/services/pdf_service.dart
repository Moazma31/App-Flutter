
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

class PdfService {
  Future<PlatformFile?> pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final file = result.files.first;

    if (file.bytes == null) {
      throw Exception('Could not read the selected PDF.');
    }

    if (file.size > 10 * 1024 * 1024) {
      throw Exception('PDF size must be less than 10 MB.');
    }

    return file;
  }

  Future<String> savePdfLocally({
    required Uint8List bytes,
    required String originalFileName,
  }) async {
    final appDirectory = await getApplicationDocumentsDirectory();

    final cvDirectory = Directory(
      path.join(appDirectory.path, 'cv_files'),
    );

    if (!await cvDirectory.exists()) {
      await cvDirectory.create(recursive: true);
    }

    final safeFileName =
        'cv_${DateTime.now().millisecondsSinceEpoch}.pdf';

    final filePath = path.join(
      cvDirectory.path,
      safeFileName,
    );

    final file = File(filePath);

    await file.writeAsBytes(bytes, flush: true);

    return file.path;
  }

  String extractText(Uint8List bytes) {
    PdfDocument? document;

    try {
      document = PdfDocument(inputBytes: bytes);

      final extractor = PdfTextExtractor(document);
      final extractedText = extractor.extractText();

      if (extractedText.trim().isEmpty) {
        throw Exception(
          'No readable text found. This may be a scanned PDF.',
        );
      }

      return extractedText.trim();
    } finally {
      document?.dispose();
    }
  }

  Future<bool> localPdfExists(String filePath) async {
    return File(filePath).exists();
  }
}
