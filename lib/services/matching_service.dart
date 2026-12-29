
import 'dart:convert';

import 'package:career_pipeline/database/local_database.dart';
import 'package:firebase_ai/firebase_ai.dart';

class MatchingService {
final LocalDatabase _database = LocalDatabase.instance;

// Same Gemini model used by AtsService.
final GenerativeModel _model =
FirebaseAI.googleAI().generativeModel(
model: 'gemini-3.5-flash-lite',
);

Future<List<String>> getStudentSkills(String userId) async {
final resume = await _database.getResume(userId);

if (resume == null) {
throw Exception('Please upload and analyze your CV first.');
}

final skillsData = resume['skills'];

if (skillsData == null || skillsData.toString().trim().isEmpty) {
throw Exception('Please analyze your CV to detect skills.');
}

try {
final decoded = jsonDecode(skillsData.toString());

if (decoded is! Map) {
throw Exception('Invalid CV skills data.');
}

final skills = <String>[];

for (final value in decoded.values) {
if (value is List) {
skills.addAll(
value
    .map((item) => item.toString().trim())
    .where((item) => item.isNotEmpty),
);
}
}

if (skills.isEmpty) {
throw Exception('No skills detected in your CV.');
}

return skills.toSet().toList();
} catch (e) {
if (e.toString().contains('No skills detected')) rethrow;
throw Exception('Could not read CV skills. Analyze your CV again.');
}
}

Future<Map<String, dynamic>> matchInternship({
required String userId,
required String internshipId,
}) async {
final studentSkills = await getStudentSkills(userId);
final internships = await _database.getAllInternships();

final internship = internships.firstWhere(
(item) => item['id'].toString() == internshipId,
orElse: () => throw Exception('Internship not found.'),
);

final requiredSkills = _parseRequiredSkills(
internship['required_skills'],
);

return _getGeminiMatch(
studentSkills: studentSkills,
requiredSkills: requiredSkills,
);
}

Future<List<Map<String, dynamic>>> getAllInternshipMatches(
String userId,
) async {
final studentSkills = await getStudentSkills(userId);
final internships = await _database.getAllInternships();

final results = <Map<String, dynamic>>[];

// Process one internship at a time to avoid excessive AI requests.
for (final internship in internships) {
final requiredSkills = _parseRequiredSkills(
internship['required_skills'],
);

final match = await _getGeminiMatch(
studentSkills: studentSkills,
requiredSkills: requiredSkills,
);

results.add({
'internship': internship,
...match,
});
}

results.sort((a, b) {
final scoreA = a['matchPercentage'] as int;
final scoreB = b['matchPercentage'] as int;
return scoreB.compareTo(scoreA);
});

return results;
}

Future<Map<String, dynamic>> _getGeminiMatch({
required List<String> studentSkills,
required List<String> requiredSkills,
}) async {
if (requiredSkills.isEmpty) {
return {
'matchPercentage': 0,
'matchedSkills': <String>[],
'missingSkills': <String>[],
'totalRequiredSkills': 0,
'message': 'No required skills were provided.',
'analysisProvider': 'Gemini AI',
};
}

final prompt = '''
You are an expert AI internship and resume matching assistant.

Compare the student's actual CV skills with the internship's required skills.

STUDENT SKILLS:
${jsonEncode(studentSkills)}

INTERNSHIP REQUIRED SKILLS:
${jsonEncode(requiredSkills)}

Evaluate:
1. Exact skill matches.
2. Equivalent skills and commonly accepted technical synonyms.
3. Relevance of each skill to the internship.
4. Overall suitability based only on the provided skills.

Return ONLY valid JSON. Do not use Markdown or code fences.

Required JSON:
{
  "matchPercentage": 65,
  "matchedSkills": ["Python"],
  "missingSkills": ["Flutter"],
  "explanation": "Short explanation of the match."
}

Rules:
- matchPercentage must be an integer from 0 to 100.
- matchedSkills must contain skills supported by the student's skills.
- missingSkills must contain internship requirements not demonstrated by the student.
- Do not invent student skills or qualifications.
- Consider genuine equivalent skills, not unrelated skills.
- Assess all required skills, not just the first few.
- Be fair, consistent and realistic.
- Return every required skill in either matchedSkills or missingSkills.
- Return valid JSON only.
''';

try {
final response = await _model.generateContent([
Content.text(prompt),
]);

final responseText = response.text;

if (responseText == null || responseText.trim().isEmpty) {
throw Exception('Gemini returned an empty matching response.');
}

final cleanJson = responseText
    .replaceAll('```json', '')
    .replaceAll('```', '')
    .trim();

final decoded = jsonDecode(cleanJson);

if (decoded is! Map) {
throw Exception('Invalid Gemini matching response.');
}

final percentage =
(decoded['matchPercentage'] as num?)?.toInt();

if (percentage == null) {
throw Exception('Gemini did not return a valid match percentage.');
}

final matchedSkills = (decoded['matchedSkills'] as List?)
    ?.map((item) => item.toString())
    .toList() ??
[];

final missingSkills = (decoded['missingSkills'] as List?)
    ?.map((item) => item.toString())
    .toList() ??
[];

final score = percentage.clamp(0, 100);

return {
'matchPercentage': score,
'matchedSkills': matchedSkills,
'missingSkills': missingSkills,
'totalRequiredSkills': requiredSkills.length,
'message': decoded['explanation']?.toString() ??
'AI internship matching completed.',
'analysisProvider': 'Gemini AI',
};
} catch (e) {
throw Exception('Gemini internship matching failed: $e');
}
}

List<String> _parseRequiredSkills(dynamic data) {
if (data == null || data.toString().trim().isEmpty) {
return [];
}

try {
final decoded = jsonDecode(data.toString());

if (decoded is List) {
return decoded
    .map((item) => item.toString().trim())
    .where((item) => item.isNotEmpty)
    .toSet()
    .toList();
}
} catch (_) {
// Read comma-separated skills if the value is not JSON.
}

return data
    .toString()
    .split(',')
    .map((skill) => skill.trim())
    .where((skill) => skill.isNotEmpty)
    .toSet()
    .toList();
}
}
