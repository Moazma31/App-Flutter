import 'dart:convert';

import 'package:career_pipeline/database/local_database.dart';
import 'package:firebase_ai/firebase_ai.dart';

class AtsService {
  final LocalDatabase _database = LocalDatabase.instance;

  final GenerativeModel _model = FirebaseAI.googleAI().generativeModel(
    model: 'gemini-3.5-flash-lite',
  );

  Future<Map<String, dynamic>> analyzeLatestResume(
      String userId,
      ) async {
    final resume = await _database.getResume(userId);

    if (resume == null) {
      throw Exception('Please upload your CV before analysis.');
    }

    final text = (resume['extracted_text'] ?? '').toString();

    if (text.trim().isEmpty) {
      throw Exception('No readable text found in your CV.');
    }

    // FIX: Prevent RangeError when CV has fewer than 20,000 characters.
    final safeText = text.length > 20000 ? text.substring(0, 20000) : text;

    final prompt = '''
You are a professional ATS resume analyzer.

Analyze the following CV carefully.

Return ONLY valid JSON. Do not use Markdown or code fences.

Required JSON structure:
{
  "atsScore": 75,
  "detectedSkills": {
    "Programming": ["Python", "Java"],
    "Web Development": ["HTML", "CSS"],
    "Database": ["SQL"],
    "Data and AI": ["Data Analysis"],
    "Tools": ["Git"]
  },
  "sections": {
    "Contact Information": true,
    "Education": true,
    "Experience": false,
    "Skills": true,
    "Projects": true,
    "Certifications": false
  },
  "wordCount": 450,
  "mistakes": [
    "Wrong: 'I has skills' | Correct: 'I have skills' | Reason: grammar"
  ],
  "strengths": [
    "Clear educational background",
    "Relevant technical skills"
  ],
  "suggestions": [
    "Add measurable project achievements",
    "Improve professional summary"
  ]
}

Rules:
- The JSON values above are only examples. Do not copy them.
- ATS score must be an integer from 0 to 100.
- Detect only skills actually present in the CV.
- Use the exact section names shown above.
- Sections must be true or false.
- Provide honest, CV-specific strengths and suggestions.
- Do not invent qualifications or experience.
- wordCount must be an integer.
- List every real spelling, grammar and wording mistake with its correction.
- Ignore line breaks and spacing caused by PDF text extraction.
- If there are no mistakes, return an empty list for mistakes.
- In suggestions, explain exactly how to improve the CV, with example sentences.

CV TEXT:
$safeText
''';

    try {
      final response = await _model.generateContent([
        Content.text(prompt),
      ]);

      final responseText = response.text;

      if (responseText == null || responseText.trim().isEmpty) {
        throw Exception('Gemini returned an empty response.');
      }

      final cleanJson = responseText
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();

      final decoded = jsonDecode(cleanJson);

      if (decoded is! Map) {
        throw Exception('Invalid Gemini analysis response.');
      }

      final aiResult = Map<String, dynamic>.from(decoded);

      final score = (aiResult['atsScore'] as num?)?.toInt() ?? 0;

      final detectedSkills = <String, List<String>>{};

      final rawSkills = aiResult['detectedSkills'];

      if (rawSkills is Map) {
        rawSkills.forEach((key, value) {
          if (value is List) {
            detectedSkills[key.toString()] =
                value.map((item) => item.toString()).toList();
          }
        });
      }

      final sections = <String, bool>{};

      const sectionNames = [
        'Contact Information',
        'Education',
        'Experience',
        'Skills',
        'Projects',
        'Certifications',
      ];

      final rawSections = aiResult['sections'];

      for (final name in sectionNames) {
        sections[name] =
        rawSections is Map ? rawSections[name] == true : false;
      }

      final wordCount = (aiResult['wordCount'] as num?)?.toInt() ??
          text.trim().split(RegExp(r'\s+')).length;

      final mistakes = (aiResult['mistakes'] as List?)
          ?.map((item) => item.toString())
          .toList() ??
          [];

      final strengths = (aiResult['strengths'] as List?)
          ?.map((item) => item.toString())
          .toList() ??
          [];

      final suggestions = (aiResult['suggestions'] as List?)
          ?.map((item) => item.toString())
          .toList() ??
          [];

      final result = <String, dynamic>{
        'atsScore': score.clamp(0, 100),
        'detectedSkills': detectedSkills,
        'sections': sections,
        'wordCount': wordCount,
        'mistakes': mistakes,
        'strengths': strengths,
        'suggestions': suggestions,
        'analyzedAt': DateTime.now().toIso8601String(),
        'analysisProvider': 'Gemini AI',
      };

      final db = await _database.database;

      await db.update(
        'resumes',
        {
          'ats_score': result['atsScore'],
          'skills': jsonEncode(detectedSkills),
          'analysis': jsonEncode(result),
        },
        where: 'id = ?',
        whereArgs: [resume['id']],
      );

      return result;
    } catch (e) {
      throw Exception('Gemini CV analysis failed: $e');
    }
  }
}