import 'package:http/http.dart' as http;
import 'dart:convert';

const String apiKey = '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';

// Step 1 — Fetch URL content
Future<String?> fetchURLContent(String url) async {
  try {
    print('Fetching URL: $url');
    
    // Fix SSL issue on Windows
    final client = http.Client();
    final response = await client.get(
      Uri.parse('https://corsproxy.io/?${Uri.encodeComponent(url)}'),
      headers: {'User-Agent': 'Mozilla/5.0'},
    );

    if (response.statusCode != 200) {
      print('URL fetch failed: ${response.statusCode}');
      return null;
    }

    String plainText = response.body
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return plainText.substring(
        0, plainText.length > 3000 ? 3000 : plainText.length);

  } catch (e) {
    print('URL fetch error: $e');
    return null;
  }
}

// Step 2 — Generate MCQs
Future<List<Map>?> generateMCQs(String topic, {String? url}) async {

  print('Generating MCQs for topic: $topic');

  // Try to fetch URL content
  String urlContext = '';
  if (url != null && url.isNotEmpty) {
    final content = await fetchURLContent(url);
    if (content != null) {
      urlContext = 'Additional context from resource: $content';
      print('URL content added to prompt');
    } else {
      print('URL failed — using topic only');
    }
  }

  final prompt = '''
Generate 3 MCQ questions to test understanding of this topic: "$topic"

$urlContext

Rules:
- Questions must be specifically about "$topic"
- Each question has exactly 4 options
- Only one correct answer
- Return ONLY JSON, no extra text, no markdown

JSON format:
{
  "questions": [
    {
      "question": "question text here",
      "options": ["option A", "option B", "option C", "option D"],
      "correct": 0
    }
  ]
}
''';

  try {
    final response = await http.post(
      Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
      },
      body: jsonEncode({
        'model': 'llama-3.3-70b-versatile',
        'max_tokens': 1000,
        'messages': [
          {'role': 'user', 'content': prompt}
        ]
      }),
    );

    final data = jsonDecode(response.body);
    final text = data['choices'][0]['message']['content'];
    final parsed = jsonDecode(text);
    return List<Map>.from(parsed['questions']);

  } catch (e) {
    print('MCQ generation failed: $e');
    return null;
  }
}

Map<String, dynamic> updateScore(
  Map<String, dynamic> card,
  int correctAnswers,
  int totalQuestions,
) {
  final List<int> intervals = [1, 3, 7, 14, 30];
  final double score = (correctAnswers / totalQuestions) * 100;

  if (score == 100) {
    card['intervalIndex'] =
        ((card['intervalIndex'] as int) + 2).clamp(0, 4);
    card['memoryStrength'] = 'strong';
  } else if (score >= 66) {
    card['intervalIndex'] =
        ((card['intervalIndex'] as int) + 1).clamp(0, 4);
    card['memoryStrength'] = 'moderate';
  } else if (score >= 33) {
    card['intervalIndex'] =
        ((card['intervalIndex'] as int) - 1).clamp(0, 4);
    card['memoryStrength'] = 'weak';
  } else {
    card['intervalIndex'] = 0;
    card['memoryStrength'] = 'forgotten';
  }

  final nextDate = DateTime.now().add(
    Duration(days: intervals[card['intervalIndex'] as int]),
  );
  card['nextReview'] = nextDate.toIso8601String().split('T')[0];

  card['history'].add({
    'date': DateTime.now().toIso8601String().split('T')[0],
    'score': score,
    'result': score >= 66 ? 'correct' : 'wrong',
  });

  return card;
}

Future<Map<String, dynamic>> onCardSave(
    Map<String, dynamic> card) async {

  print('Processing card: ${card['topic']}');

  // Generate MCQs
  final questions = await generateMCQs(
    card['topic'],
    url: card['url'],
  );

  if (questions != null) {
    card['mcqs'] = questions;
    card['mcqStatus'] = 'ready';
    print('MCQs ready — ${questions.length} questions generated');
  } else {
    card['mcqStatus'] = 'failed';
    print('MCQ generation failed — fallback to remembered/forgot');
  }

  return card;
}

void main() async {

  // Simulate a card saved by user
  Map<String, dynamic> newCard = {
    'id': '001',
    'insight': 'Gradient descent minimizes loss by moving opposite to gradient',
    'topic': 'Machine Learning',
    'url': '',
    'intervalIndex': 0,
    'history': [],
    'mcqs': [],
    'mcqStatus': 'generating',
  };

  print('--- SAVING CARD ---');
  final savedCard = await onCardSave(newCard);

  print('\n--- CARD SAVED ---');
  print('Status: ${savedCard['mcqStatus']}');
  print('Questions:');

  final mcqs = savedCard['mcqs'] as List;
  for (int i = 0; i < mcqs.length; i++) {
    print('\nQ${i + 1}: ${mcqs[i]['question']}');
    final options = mcqs[i]['options'] as List;
    for (int j = 0; j < options.length; j++) {
      print('  ${j + 1}. ${options[j]}');
    }
    print('  Correct: option ${mcqs[i]['correct'] + 1}');
  }
}

