
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_ai/firebase_ai.dart';

import 'package:career_pipeline/database/local_database.dart';
import 'package:career_pipeline/services/firestore_service.dart';

class InternshipsScreen extends StatefulWidget {
const InternshipsScreen({super.key});

@override
State<InternshipsScreen> createState() => _InternshipsScreenState();
}

class _InternshipsScreenState extends State<InternshipsScreen> {
final LocalDatabase _database = LocalDatabase.instance;
final FirestoreService _firestoreService = FirestoreService();

final GenerativeModel _model =
FirebaseAI.googleAI().generativeModel(
model: 'gemini-3.5-flash-lite',
);

List<Map<String, dynamic>> _internships = [];
List<Map<String, dynamic>> _applications = [];

Map<String, Map<String, dynamic>> _matches = {};

bool _isLoading = true;
bool _hasResume = false;
bool _isApplying = false;

String? _errorMessage;
String _resumeText = '';

@override
void initState() {
super.initState();
_loadInternships();
}

Future<void> _loadInternships() async {
if (!mounted) return;

setState(() {
_isLoading = true;
_errorMessage = null;
});

try {
final user = FirebaseAuth.instance.currentUser;

if (user == null) {
throw Exception('Please login first.');
}

try {
final onlineInternships =
await _firestoreService.getOnlineInternships();

for (final internship in onlineInternships) {
final local = Map<String, dynamic>.from(internship);

local['is_active'] =
local['is_active'] == true ? 1 : 0;

local['created_at'] =
_convertTimestamp(local['created_at']);

await _database.saveInternship(local);
}
} catch (e) {
debugPrint('Using cached internships: $e');
}

final allInternships =
await _database.getAllInternships();

final activeInternships = allInternships.where((item) {
return item['is_active'] == 1 ||
item['is_active'] == true;
}).toList();

try {
final onlineApplications =
await _firestoreService.getStudentApplications();

for (final application in onlineApplications) {
final local =
Map<String, dynamic>.from(application);

local['applied_at'] =
_convertTimestamp(local['applied_at']);

local['updated_at'] =
_convertTimestamp(local['updated_at']);

await _database.saveApplication(local);
}
} catch (e) {
debugPrint('Using cached applications: $e');
}

final applications =
await _database.getStudentApplications(user.uid);

final resume =
await _database.getResume(user.uid);

final resumeText =
(resume?['extracted_text'] ?? '').toString();

if (resumeText.trim().isEmpty) {
if (!mounted) return;

setState(() {
_internships = activeInternships;
_applications = applications;
_hasResume = false;
_isLoading = false;
});

return;
}

final matches = <String, Map<String, dynamic>>{};

// Reuse saved application percentages where available.
for (final application in applications) {
final internshipId =
application['internship_id']?.toString();

final savedPercentage =
application['match_percentage'];

if (internshipId != null &&
savedPercentage is num) {
matches[internshipId] = {
'matchPercentage': savedPercentage.toInt(),
'matchedSkills': <String>[],
'missingSkills': <String>[],
'explanation': 'Previously saved Gemini AI match.',
};
}
}

// Calculate Gemini AI match for internships not yet applied to.
for (final internship in activeInternships) {
final id = internship['id'].toString();

if (matches.containsKey(id)) continue;

try {
final result = await _calculateAiMatch(
resumeText: resumeText,
internship: internship,
);

matches[id] = result;
} catch (e) {
debugPrint('Gemini matching failed for $id: $e');
}
}

if (!mounted) return;

setState(() {
_internships = activeInternships;
_applications = applications;
_matches = matches;
_resumeText = resumeText;
_hasResume = true;
_isLoading = false;
});
} catch (e) {
if (!mounted) return;

setState(() {
_errorMessage =
e.toString().replaceFirst('Exception: ', '');
_isLoading = false;
});
}
}

Future<Map<String, dynamic>> _calculateAiMatch({
required String resumeText,
required Map<String, dynamic> internship,
}) async {
final requiredSkills =
_parseSkills(internship['required_skills']);

final prompt = '''
You are an expert AI internship recruitment evaluator.

Compare the student's CV with the internship requirements.

STUDENT CV:
${resumeText.length > 18000 ? resumeText.substring(0, 18000) : resumeText}

INTERNSHIP:
Title: ${internship['title'] ?? ''}
Company: ${internship['company'] ?? ''}
Description: ${internship['description'] ?? ''}
Required Skills: ${requiredSkills.join(', ')}

Evaluate:
1. Technical skills.
2. Relevant projects and experience.
3. Education and relevant knowledge.
4. Evidence of practical ability.
5. Overall suitability for this particular internship.

Return ONLY valid JSON in this exact structure:

{
  "matchPercentage": 75,
  "matchedSkills": ["Python", "SQL"],
  "missingSkills": ["Power BI"],
  "explanation": "Short explanation of the match."
}

Rules:
- matchPercentage must be an integer from 0 to 100.
- Judge the complete CV, not just exact skill-name matches.
- Consider relevant transferable skills.
- Do not assume a skill or experience that is not supported by the CV.
- matchedSkills must contain skills supported by the CV.
- missingSkills must contain required skills not demonstrated in the CV.
- Do not give every candidate a high score.
- Be objective and honest.
- Do not copy the example values.
''';

final response = await _model.generateContent([
Content.text(prompt),
]);

final responseText = response.text;

if (responseText == null ||
responseText.trim().isEmpty) {
throw Exception('Gemini returned an empty match result.');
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
throw Exception('Gemini did not return a valid percentage.');
}

return {
'matchPercentage': percentage.clamp(0, 100),
'matchedSkills': _stringList(decoded['matchedSkills']),
'missingSkills': _stringList(decoded['missingSkills']),
'explanation':
decoded['explanation']?.toString() ??
'AI comparison completed.',
'provider': 'Gemini AI',
};
}

List<String> _parseSkills(dynamic data) {
if (data == null) return [];

try {
final decoded = jsonDecode(data.toString());

if (decoded is List) {
return decoded
    .map((e) => e.toString().trim())
    .where((e) => e.isNotEmpty)
    .toSet()
    .toList();
}
} catch (_) {
// Support comma-separated skill values.
}

return data
    .toString()
    .replaceAll('[', '')
    .replaceAll(']', '')
    .replaceAll('"', '')
    .split(',')
    .map((e) => e.trim())
    .where((e) => e.isNotEmpty)
    .toSet()
    .toList();
}

List<String> _stringList(dynamic value) {
if (value is! List) return [];

return value
    .map((item) => item.toString())
    .toList();
}

String _convertTimestamp(dynamic value) {
if (value is Timestamp) {
return value.toDate().toIso8601String();
}

if (value is DateTime) {
return value.toIso8601String();
}

return value?.toString() ??
DateTime.now().toIso8601String();
}

bool _hasApplied(String internshipId) {
return _applications.any((application) {
return application['internship_id']?.toString() ==
internshipId;
});
}

Future<void> _quickApply(
Map<String, dynamic> internship,
) async {
if (_isApplying) return;

final user = FirebaseAuth.instance.currentUser;

if (user == null) {
_showMessage('Please login first.');
return;
}

final internshipId = internship['id'].toString();

if (_hasApplied(internshipId)) {
_showMessage(
'You have already applied for this internship.',
);
return;
}

if (!_hasResume) {
_showMessage(
'Please upload and analyze your CV first.',
);
return;
}

final match = _matches[internshipId];

if (match == null) {
_showMessage(
'AI matching is unavailable. Please refresh.',
);
return;
}

setState(() => _isApplying = true);

try {
final now = DateTime.now().toIso8601String();

final applicationId =
'${user.uid}_${internshipId}_${DateTime.now().millisecondsSinceEpoch}';

final matchPercentage =
(match['matchPercentage'] as num).toDouble();

// Save the same Gemini score to Firestore and SQLite.
await _firestoreService.submitApplication(
applicationId: applicationId,
internshipId: internshipId,
matchPercentage: matchPercentage,
);

await _database.saveApplication({
'id': applicationId,
'student_id': user.uid,
'internship_id': internshipId,
'status': 'pending',
'match_percentage': matchPercentage,
'applied_at': now,
'updated_at': now,
});

await _loadInternships();

if (!mounted) return;

_showMessage('Application submitted successfully.');
} catch (e) {
if (!mounted) return;

_showMessage(
e.toString().replaceFirst('Exception: ', ''),
);
} finally {
if (mounted) {
setState(() => _isApplying = false);
}
}
}

void _showMessage(String message) {
if (!mounted) return;

ScaffoldMessenger.of(context).showSnackBar(
SnackBar(content: Text(message)),
);
}

void _showInternshipDetails(
Map<String, dynamic> internship,
) {
final id = internship['id'].toString();
final match = _matches[id];

final requiredSkills =
_parseSkills(internship['required_skills']);

showModalBottomSheet(
context: context,
isScrollControlled: true,
builder: (context) {
return SafeArea(
child: Padding(
padding: const EdgeInsets.all(22),
child: SingleChildScrollView(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
mainAxisSize: MainAxisSize.min,
children: [
Text(
internship['title']?.toString() ??
'Internship',
style: const TextStyle(
fontSize: 22,
fontWeight: FontWeight.bold,
),
),
const SizedBox(height: 8),
Text(
internship['company']?.toString() ??
'Company',
style: const TextStyle(
color: Colors.blueGrey,
),
),
const SizedBox(height: 18),
const Text(
'Description',
style: TextStyle(
fontWeight: FontWeight.bold,
),
),
const SizedBox(height: 6),
Text(
internship['description']?.toString() ??
'No description available.',
),
const SizedBox(height: 18),
const Text(
'Required Skills',
style: TextStyle(
fontWeight: FontWeight.bold,
),
),
const SizedBox(height: 6),
Text(
requiredSkills.isEmpty
? 'Not specified'
    : requiredSkills.join(', '),
),
const SizedBox(height: 18),
if (match != null) ...[
Text(
'Gemini AI Match: ${match['matchPercentage']}%',
style: const TextStyle(
fontWeight: FontWeight.bold,
color: Color(0xFF2563EB),
fontSize: 18,
),
),
const SizedBox(height: 10),
const Text(
'Matched Skills',
style: TextStyle(
fontWeight: FontWeight.bold,
),
),
Text(
_stringList(match['matchedSkills']).isEmpty
? 'No confirmed matched skills.'
    : _stringList(match['matchedSkills']).join(', '),
),
const SizedBox(height: 10),
const Text(
'Missing Skills',
style: TextStyle(
fontWeight: FontWeight.bold,
),
),
Text(
_stringList(match['missingSkills']).isEmpty
? 'No missing skills identified.'
    : _stringList(match['missingSkills']).join(', '),
),
const SizedBox(height: 10),
Text(
match['explanation']?.toString() ?? '',
),
],
const SizedBox(height: 22),
SizedBox(
width: double.infinity,
child: ElevatedButton(
onPressed: _isApplying
? null
    : () {
Navigator.pop(context);
_quickApply(internship);
},
child: const Text('Quick Apply'),
),
),
],
),
),
),
);
},
);
}

@override
Widget build(BuildContext context) {
return Scaffold(
appBar: AppBar(
title: const Text('Find Internships'),
actions: [
IconButton(
onPressed: _isLoading ? null : _loadInternships,
icon: const Icon(Icons.refresh),
tooltip: 'Refresh',
),
],
),
body: _buildBody(),
);
}

Widget _buildBody() {
if (_isLoading) {
return const Center(
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
CircularProgressIndicator(),
SizedBox(height: 14),
Text('Gemini AI is analyzing internships...'),
],
),
);
}

if (_errorMessage != null) {
return Center(
child: Padding(
padding: const EdgeInsets.all(24),
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
const Icon(
Icons.error_outline,
size: 55,
color: Colors.red,
),
const SizedBox(height: 12),
Text(
_errorMessage!,
textAlign: TextAlign.center,
),
const SizedBox(height: 15),
ElevatedButton(
onPressed: _loadInternships,
child: const Text('Try Again'),
),
],
),
),
);
}

if (_internships.isEmpty) {
return const Center(
child: Padding(
padding: EdgeInsets.all(25),
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
Icon(
Icons.work_off_outlined,
size: 65,
color: Colors.blueGrey,
),
SizedBox(height: 15),
Text(
'No internships available yet.',
style: TextStyle(
fontSize: 17,
fontWeight: FontWeight.bold,
),
),
SizedBox(height: 6),
Text(
'Please check again later.',
textAlign: TextAlign.center,
),
],
),
),
);
}

return RefreshIndicator(
onRefresh: _loadInternships,
child: ListView(
padding: const EdgeInsets.all(16),
children: [
if (!_hasResume)
Container(
padding: const EdgeInsets.all(14),
margin: const EdgeInsets.only(bottom: 15),
decoration: BoxDecoration(
color: Colors.orange.shade50,
borderRadius: BorderRadius.circular(12),
),
child: const Text(
'Upload and analyze your CV to see AI match percentages and apply.',
style: TextStyle(color: Colors.deepOrange),
),
),
Text(
'${_internships.length} Available Internships',
style: const TextStyle(
fontSize: 19,
fontWeight: FontWeight.bold,
),
),
const SizedBox(height: 15),
..._internships.map(_buildInternshipCard),
],
),
);
}

Widget _buildInternshipCard(
Map<String, dynamic> internship,
) {
final id = internship['id'].toString();
final match = _matches[id];

final percentage =
(match?['matchPercentage'] as num?)?.toDouble() ?? 0.0;

final applied = _hasApplied(id);

return Card(
color: Colors.white,
elevation: 1,
margin: const EdgeInsets.only(bottom: 15),
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(15),
),
child: Padding(
padding: const EdgeInsets.all(17),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
const CircleAvatar(
backgroundColor: Color(0xFFE8F0FF),
child: Icon(
Icons.work_outline,
color: Color(0xFF2563EB),
),
),
const SizedBox(width: 12),
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(
internship['title']?.toString() ??
'Internship',
style: const TextStyle(
fontSize: 17,
fontWeight: FontWeight.bold,
),
),
Text(
internship['company']?.toString() ??
'Company',
style: const TextStyle(
color: Colors.blueGrey,
),
),
],
),
),
],
),
const SizedBox(height: 16),
Row(
children: [
const Icon(
Icons.location_on_outlined,
size: 18,
color: Colors.blueGrey,
),
const SizedBox(width: 5),
Expanded(
child: Text(
internship['location']?.toString() ??
'Location not specified',
),
),
],
),
const SizedBox(height: 15),
if (match != null) ...[
Row(
mainAxisAlignment:
MainAxisAlignment.spaceBetween,
children: [
const Text(
'Gemini AI Skills Match',
style: TextStyle(
fontWeight: FontWeight.w600,
),
),
Text(
'${percentage.toStringAsFixed(0)}%',
style: const TextStyle(
color: Color(0xFF2563EB),
fontWeight: FontWeight.bold,
fontSize: 17,
),
),
],
),
const SizedBox(height: 8),
ClipRRect(
borderRadius: BorderRadius.circular(10),
child: LinearProgressIndicator(
value: (percentage / 100).clamp(0.0, 1.0),
minHeight: 8,
backgroundColor: Colors.grey.shade200,
color: percentage >= 70
? Colors.green
    : Colors.orange,
),
),
] else
const Text(
'AI match unavailable. Refresh to retry.',
style: TextStyle(color: Colors.blueGrey),
),
const SizedBox(height: 16),
Row(
children: [
Expanded(
child: OutlinedButton(
onPressed: () =>
_showInternshipDetails(internship),
child: const Text('View Details'),
),
),
const SizedBox(width: 10),
Expanded(
child: ElevatedButton(
onPressed: applied ||
!_hasResume ||
match == null ||
_isApplying
? null
    : () => _quickApply(internship),
child: Text(
_isApplying
? 'Applying...'
    : applied
? 'Applied'
    : 'Quick Apply',
),
),
),
],
),
],
),
),
);
}
}
