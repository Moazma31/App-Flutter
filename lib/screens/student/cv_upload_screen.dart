
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:career_pipeline/services/pdf_service.dart';
import 'package:career_pipeline/database/local_database.dart';

class CvUploadScreen extends StatefulWidget {
  const CvUploadScreen({super.key});

  @override
  State<CvUploadScreen> createState() => _CvUploadScreenState();
}

class _CvUploadScreenState extends State<CvUploadScreen> {
  final PdfService _pdfService = PdfService();
  final LocalDatabase _database = LocalDatabase.instance;

  PlatformFile? _selectedFile;

  bool _isSaving = false;
  String? _savedFilePath;
  String? _extractedText;

  @override
  void initState() {
    super.initState();
    _loadSavedCv();
  }

  Future<void> _loadSavedCv() async {
    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) return;

      final savedResume = await _database.getResume(user.uid);

      if (!mounted || savedResume == null) return;

      final filePath = savedResume['file_path'] as String?;

      if (filePath != null &&
          await _pdfService.localPdfExists(filePath)) {
        setState(() {
          _savedFilePath = filePath;
          _extractedText = savedResume['extracted_text'] as String?;
        });
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Could not load saved CV: $e');
      }
    }
  }

  Future<void> _selectPdf() async {
    try {
      final file = await _pdfService.pickPdf();

      if (!mounted || file == null) return;

      setState(() {
        _selectedFile = file;
        _savedFilePath = null;
        _extractedText = null;
      });
    } catch (e) {
      _showMessage(_cleanError(e));
    }
  }

  Future<void> _saveCv() async {
    if (_selectedFile == null || _selectedFile!.bytes == null) {
      _showMessage('Please select a PDF CV first.');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('Please login before saving your CV.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final bytes = _selectedFile!.bytes!;

      final extractedText = _pdfService.extractText(bytes);

      final filePath = await _pdfService.savePdfLocally(
        bytes: bytes,
        originalFileName: _selectedFile!.name,
      );

      final resumeId =
          '${user.uid}_${DateTime.now().millisecondsSinceEpoch}';

      await _database.saveResume({
        'id': resumeId,
        'user_id': user.uid,
        'file_name': _selectedFile!.name,
        'file_path': filePath,
        'extracted_text': extractedText,
        'ats_score': 0,
        'skills': '',
        'analysis': '',
        'uploaded_at': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;

      setState(() {
        _savedFilePath = filePath;
        _extractedText = extractedText;
        _selectedFile = null;
      });

      _showMessage('Your CV has been saved successfully.');
    } catch (e) {
      if (mounted) {
        _showMessage(_cleanError(e));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  String _cleanError(Object error) {
    return error.toString().replaceFirst('Exception: ', '');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Upload Your CV'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              const Icon(
                Icons.cloud_upload_outlined,
                size: 85,
                color: Color(0xFF2563EB),
              ),
              const SizedBox(height: 20),
              const Text(
                'Upload Your Resume',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Choose your PDF CV. It will be saved on this device and its text will be stored in your local database.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.blueGrey,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.picture_as_pdf,
                      size: 48,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _selectedFile?.name ??
                          (_savedFilePath != null
                              ? 'CV saved on this device'
                              : 'No PDF selected'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _isSaving ? null : _selectPdf,
                      icon: const Icon(Icons.folder_open),
                      label: const Text('Choose PDF'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _saveCv,
                  icon: const Icon(Icons.save_outlined),
                  label: _isSaving
                      ? const Text('Saving CV...')
                      : const Text('Save CV Locally'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              if (_isSaving) ...[
                const SizedBox(height: 18),
                const LinearProgressIndicator(),
              ],
              if (_savedFilePath != null) ...[
                const SizedBox(height: 25),
                const Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.check_circle,
                      color: Colors.green,
                    ),
                    title: Text('CV Saved Successfully'),
                    subtitle: Text(
                      'Your PDF is saved in device storage and its record is in SQLite.',
                    ),
                  ),
                ),
              ],
              if (_extractedText != null) ...[
                const SizedBox(height: 18),
                const Text(
                  'Extracted CV Text',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _extractedText!,
                    maxLines: 15,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
