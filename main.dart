import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

// ─── MCQ Model ─────────────────────────────────────────────────────────────────
class McqQuestion {
  final String question;
  final List<String> options; // exactly 4
  final int correct;          // 0-based index
  const McqQuestion({required this.question, required this.options, required this.correct});
}

// ─── Groq MCQ Generator ────────────────────────────────────────────────────────
const String _kGroqKey = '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';

Future<List<McqQuestion>?> generateMCQs(Insight ins) async {
  final prompt = '''
You are a spaced-repetition quiz generator.
A student saved this flashcard:

INSIGHT: "${ins.text}"
TOPIC: "${ins.topic}"
${ins.source.isNotEmpty ? 'SOURCE: "${ins.source}"' : ''}

Generate exactly 3 multiple-choice questions that directly test understanding of the insight above.
Questions must be SPECIFIC to the insight text — not generic topic trivia.

Rules:
- Each question has exactly 4 options.
- Exactly one correct answer.
- Wrong options must be plausible but clearly wrong to someone who knows the insight.
- Return ONLY valid JSON, no markdown, no extra text.

JSON format:
{
  "questions": [
    {
      "question": "...",
      "options": ["...", "...", "...", "..."],
      "correct": 0
    }
  ]
}''';

  try {
    final res = await http.post(
      Uri.parse('https://api.groq.com/openai/v1/chat/completions'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $_kGroqKey'},
      body: jsonEncode({
        'model': 'llama-3.3-70b-versatile',
        'max_tokens': 1000,
        'messages': [{'role': 'user', 'content': prompt}],
      }),
    );
    final data = jsonDecode(res.body);
    String text = data['choices'][0]['message']['content'] as String;
    text = text.replaceAll(RegExp(r'```json|```'), '').trim();
    final parsed = jsonDecode(text) as Map<String, dynamic>;
    return (parsed['questions'] as List).map((q) => McqQuestion(
      question: q['question'] as String,
      options: List<String>.from(q['options'] as List),
      correct: q['correct'] as int,
    )).toList();
  } catch (e) {
    debugPrint('MCQ generation error: $e');
    return null;
  }
}

void main() => runApp(const KnowledgeApp());

// ─── SR Intervals (prototype: seconds; production: days) ──────────────────────
// level: 0=30s  1=1m  2=5m  3=10m  4=1h  5=3h  6=1d  7=3d  8=7d  9=14d
const List<int> kSRIntervals = [30, 60, 300, 600, 3600, 10800, 86400, 259200, 604800, 1209600];
const List<String> kSRLabels = ['30s','1m','5m','10m','1h','3h','1d','3d','7d','14d'];

int srNextLevel(int level, bool remembered) {
  if (remembered) return (level + 1).clamp(0, kSRIntervals.length - 1);
  return (level - 2).clamp(0, kSRIntervals.length - 1);
}

Duration srDueIn(Insight ins) {
  final elapsedSec = DateTime.now().difference(ins.lastReviewedAt).inSeconds;
  final needed = kSRIntervals[ins.srLevel];
  final remaining = needed - elapsedSec;
  return remaining <= 0 ? Duration.zero : Duration(seconds: remaining);
}

// ─── Data Model ────────────────────────────────────────────────────────────────
class Insight {
  final String id;
  final String text;
  final String topic;
  final String source;
  final DateTime createdAt;
  final DateTime lastReviewedAt;
  final int srLevel;
  final int reviewCount;
  final bool spacedReminder;

  const Insight({
    required this.id,
    required this.text,
    required this.topic,
    required this.source,
    required this.createdAt,
    required this.lastReviewedAt,
    required this.srLevel,
    required this.reviewCount,
    required this.spacedReminder,
  });

  Insight copyWith({
    DateTime? lastReviewedAt,
    int? srLevel,
    int? reviewCount,
  }) =>
      Insight(
        id: id,
        text: text,
        topic: topic,
        source: source,
        createdAt: createdAt,
        lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
        srLevel: srLevel ?? this.srLevel,
        reviewCount: reviewCount ?? this.reviewCount,
        spacedReminder: spacedReminder,
      );
}

// ─── Topic Model ───────────────────────────────────────────────────────────────
class TopicItem {
  final String label;
  final Color bg, sel, text, selText, border;
  bool isSelected;
  TopicItem({required this.label, required this.bg, required this.sel, required this.text, required this.selText, required this.border, this.isSelected = false});
}

List<TopicItem> buildTopics() => [
  TopicItem(label:'Psychology', bg:const Color(0xFFF0E8F8), sel:const Color(0xFFC8B4E8), text:const Color(0xFF7050A0), selText:const Color(0xFF4A2880), border:const Color(0xFFE0D0F0)),
  TopicItem(label:'Marketing',  bg:const Color(0xFFFCE8F0), sel:const Color(0xFFF0B8D0), text:const Color(0xFFA03060), selText:const Color(0xFF700040), border:const Color(0xFFF0C8D8), isSelected:true),
  TopicItem(label:'Tech',       bg:const Color(0xFFE8F0FC), sel:const Color(0xFFB8CEF0), text:const Color(0xFF3050A0), selText:const Color(0xFF103080), border:const Color(0xFFC8D8F0)),
  TopicItem(label:'Health',     bg:const Color(0xFFE8F5E8), sel:const Color(0xFFB8E0C0), text:const Color(0xFF307050), selText:const Color(0xFF105030), border:const Color(0xFFC8E0C8)),
  TopicItem(label:'Finance',    bg:const Color(0xFFFDF0E0), sel:const Color(0xFFF8D8A0), text:const Color(0xFF906030), selText:const Color(0xFF704010), border:const Color(0xFFF0D8B0)),
  TopicItem(label:'Design',     bg:const Color(0xFFE8F5F5), sel:const Color(0xFFA8D8D8), text:const Color(0xFF207080), selText:const Color(0xFF005060), border:const Color(0xFFB8E0E0)),
];

Color topicAccent(String topic) {
  const map = {
    'Psychology': Color(0xFFC8B4E8), 'Marketing': Color(0xFFF0B8D0),
    'Tech': Color(0xFFB8CEF0), 'Health': Color(0xFFB8E0C0),
    'Finance': Color(0xFFF8D8A0), 'Design': Color(0xFFA8D8D8),
  };
  return map[topic] ?? const Color(0xFFC8B4E8);
}

// ─── App ───────────────────────────────────────────────────────────────────────
class KnowledgeApp extends StatefulWidget {
  const KnowledgeApp({super.key});
  @override State<KnowledgeApp> createState() => _KnowledgeAppState();
}

class _KnowledgeAppState extends State<KnowledgeApp> {
  ThemeMode _themeMode = ThemeMode.light;
  final List<Insight> _insights = [];
  // SR timers: insightId -> Timer
  final Map<String, Timer> _srTimers = {};
  Insight? _pendingReview;

  void _toggleTheme() => setState(() {
    _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
  });

  void _addInsight(Insight ins) {
    setState(() => _insights.add(ins));
    if (ins.spacedReminder) _scheduleSR(ins);
  }

  void _scheduleSR(Insight ins) {
    _srTimers[ins.id]?.cancel();
    final delay = srDueIn(ins);
    if (delay == Duration.zero) {
      _triggerReview(ins);
    } else {
      _srTimers[ins.id] = Timer(delay, () => _triggerReview(ins));
    }
  }

  void _triggerReview(Insight ins) {
    // Find latest version of insight
    final current = _insights.firstWhere((i) => i.id == ins.id, orElse: () => ins);
    if (mounted) setState(() => _pendingReview = current);
  }

  void _handleReviewResult(bool remembered) {
    final ins = _pendingReview;
    if (ins == null) return;
    final newLevel = srNextLevel(ins.srLevel, remembered);
    final updated = ins.copyWith(
      srLevel: newLevel,
      lastReviewedAt: DateTime.now(),
      reviewCount: ins.reviewCount + 1,
    );
    setState(() {
      final idx = _insights.indexWhere((i) => i.id == ins.id);
      if (idx != -1) _insights[idx] = updated;
      _pendingReview = null;
    });
    if (updated.spacedReminder) _scheduleSR(updated);
  }

  void _dismissReview() => setState(() => _pendingReview = null);

  @override
  void dispose() {
    for (final t in _srTimers.values) t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Knowledge Garden',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        fontFamily: 'Nunito', brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFDF8F3),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFC8B4E8), background: const Color(0xFFFDF8F3)),
      ),
      darkTheme: ThemeData(
        fontFamily: 'Nunito', brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F0C1A),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFC8B4E8), brightness: Brightness.dark, background: const Color(0xFF0F0C1A)),
      ),
      home: _AppShell(
        themeMode: _themeMode,
        onToggleTheme: _toggleTheme,
        insights: _insights,
        onSave: _addInsight,
        pendingReview: _pendingReview,
        onReviewResult: _handleReviewResult,
        onDismissReview: _dismissReview,
      ),
    );
  }
}

// ─── App Shell ─────────────────────────────────────────────────────────────────
class _AppShell extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final List<Insight> insights;
  final Function(Insight) onSave;
  final Insight? pendingReview;
  final Function(bool) onReviewResult;
  final VoidCallback onDismissReview;
  const _AppShell({required this.themeMode, required this.onToggleTheme, required this.insights, required this.onSave, required this.pendingReview, required this.onReviewResult, required this.onDismissReview});
  @override State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  int _tab = 0;

  bool get _isDark => widget.themeMode == ThemeMode.dark;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Scaffold(
          body: IndexedStack(
            index: _tab,
            children: [
              CaptureScreen(
                themeMode: widget.themeMode,
                onToggleTheme: widget.onToggleTheme,
                onSave: widget.onSave,
                insights: widget.insights,
              ),
              CalendarTab(
                themeMode: widget.themeMode,
                insights: widget.insights,
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: _isDark ? Colors.white10 : Colors.black12)),
            ),
            child: BottomNavigationBar(
              currentIndex: _tab,
              onTap: (i) => setState(() => _tab = i),
              elevation: 0,
              backgroundColor: _isDark ? const Color(0xFF0F0C1A) : Colors.white,
              selectedItemColor: const Color(0xFF9070D0),
              unselectedItemColor: Colors.grey,
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.add_circle_outline_rounded), activeIcon: Icon(Icons.add_circle_rounded), label: 'Capture'),
                BottomNavigationBarItem(icon: Icon(Icons.calendar_month_outlined), activeIcon: Icon(Icons.calendar_month_rounded), label: 'Calendar'),
              ],
            ),
          ),
        ),
        // SR Review overlay
        if (widget.pendingReview != null)
          _SRReviewOverlay(
            insight: widget.pendingReview!,
            isDark: _isDark,
            onRemembered: () => widget.onReviewResult(true),
            onForgot: () => widget.onReviewResult(false),
            onDismiss: widget.onDismissReview,
          ),
      ],
    );
  }
}

// ─── SR Review Overlay ─────────────────────────────────────────────────────────
class _SRReviewOverlay extends StatefulWidget {
  final Insight insight;
  final bool isDark;
  final VoidCallback onRemembered;
  final VoidCallback onForgot;
  final VoidCallback onDismiss;
  const _SRReviewOverlay({required this.insight, required this.isDark, required this.onRemembered, required this.onForgot, required this.onDismiss});
  @override State<_SRReviewOverlay> createState() => _SRReviewOverlayState();
}

class _SRReviewOverlayState extends State<_SRReviewOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _fade;
  late Animation<Offset> _slide;

  // Phase 1: original reveal flow
  bool _revealed = false;

  // Phase 2: MCQ state (entered after tapping "Reveal & judge")
  bool _mcqPhase = false;
  bool _mcqLoading = false;
  List<McqQuestion>? _mcqs;
  String? _mcqError;
  int _currentQ = 0;
  int? _selectedAnswer;
  bool _answered = false;
  int _correctCount = 0;

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    _ctrl = AnimationController(duration: const Duration(milliseconds: 400), vsync: this);
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero)
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward();
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  Color get _card  => widget.isDark ? const Color(0xFF1A1428) : Colors.white;
  Color get _border => widget.isDark ? const Color(0xFF2E2545) : const Color(0xFFE8DDD4);
  Color get _txt   => widget.isDark ? const Color(0xFFEDE8F5) : const Color(0xFF2A1A0A);
  Color get _muted => widget.isDark ? const Color(0xFF8A7AA0) : const Color(0xFF9A8A7A);

  // Called when user taps "👁 Reveal & judge" — fetch MCQs from Groq
  Future<void> _onReveal() async {
    HapticFeedback.lightImpact();
    setState(() { _revealed = true; _mcqPhase = true; _mcqLoading = true; });
    final questions = await generateMCQs(widget.insight);
    if (!mounted) return;
    setState(() {
      _mcqLoading = false;
      if (questions != null && questions.isNotEmpty) {
        _mcqs = questions;
      } else {
        _mcqError = 'Could not generate questions. Rate yourself below.';
      }
    });
  }

  void _selectOption(int idx) {
    if (_answered) return;
    HapticFeedback.lightImpact();
    final isCorrect = idx == _mcqs![_currentQ].correct;
    if (isCorrect) _correctCount++;
    setState(() { _selectedAnswer = idx; _answered = true; });
  }

  void _nextQuestion() {
    if (_currentQ + 1 < _mcqs!.length) {
      setState(() { _currentQ++; _selectedAnswer = null; _answered = false; });
    } else {
      // All done — determine remembered (≥ 2/3 correct)
      final remembered = _correctCount >= ((_mcqs!.length * 2) / 3).ceil();
      remembered ? widget.onRemembered() : widget.onForgot();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ins = widget.insight;
    final lvl = ins.srLevel;
    final nextRemember = kSRLabels[(lvl + 1).clamp(0, kSRLabels.length - 1)];
    final nextForgot   = kSRLabels[(lvl - 2).clamp(0, kSRLabels.length - 1)];

    return FadeTransition(
      opacity: _fade,
      child: Material(
        color: Colors.black54,
        child: SafeArea(
          child: Center(
            child: SlideTransition(
              position: _slide,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
                decoration: BoxDecoration(
                  color: _card,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: _border, width: 1.5),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 40, offset: const Offset(0, 16))],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ── Header (unchanged) ──────────────────────────────
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: widget.isDark
                                ? [const Color(0xFF2E2050), const Color(0xFF1A2A45)]
                                : [const Color(0xFFE8D5F5), const Color(0xFFD5E8F5)],
                          ),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: topicAccent(ins.topic).withOpacity(0.3),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(ins.topic, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF9070D0), letterSpacing: 0.4)),
                            ),
                            const Spacer(),
                            Text('🔔 Time to review!', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: widget.isDark ? const Color(0xFFD0C0F0) : const Color(0xFF4A3A6A))),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: widget.onDismiss,
                              child: Icon(Icons.close_rounded, size: 20, color: _muted),
                            ),
                          ],
                        ),
                      ),

                      // ── Scrollable body ─────────────────────────────────
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Level progress (unchanged)
                              Row(
                                children: [
                                  Text('Level ${lvl + 1} / ${kSRIntervals.length}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.6)),
                                  const Spacer(),
                                  Text('×${ins.reviewCount} reviews', style: TextStyle(fontSize: 11, color: _muted)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: (lvl + 1) / kSRIntervals.length,
                                  backgroundColor: widget.isDark ? const Color(0xFF2E2545) : const Color(0xFFE8DDD4),
                                  valueColor: const AlwaysStoppedAnimation(Color(0xFF9070D0)),
                                  minHeight: 5,
                                ),
                              ),
                              const SizedBox(height: 20),

                              // Flashcard text (unchanged)
                              Text('CAN YOU RECALL THIS?', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 1.0)),
                              const SizedBox(height: 10),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: widget.isDark ? const Color(0xFF251E35) : const Color(0xFFFDF5FF),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: _border),
                                ),
                                child: Text(ins.text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _txt, height: 1.5)),
                              ),
                              if (ins.source.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Row(children: [
                                  Icon(Icons.link_rounded, size: 13, color: _muted),
                                  const SizedBox(width: 4),
                                  Expanded(child: Text(ins.source, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: _muted))),
                                ]),
                              ],

                              // ── Phase switch ───────────────────────────
                              if (!_revealed) ...[
                                // Original "Reveal & judge" button
                                const SizedBox(height: 16),
                                GestureDetector(
                                  onTap: _onReveal,
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    decoration: BoxDecoration(
                                      color: widget.isDark ? const Color(0xFF2A1E40) : const Color(0xFFF0E8FA),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: widget.isDark ? const Color(0xFF4A3A70) : const Color(0xFFD8C8F0)),
                                    ),
                                    child: const Center(
                                      child: Text('👁 Reveal & judge', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF9070D0))),
                                    ),
                                  ),
                                ),

                              ] else if (_mcqLoading) ...[
                                // Loading state while Groq generates questions
                                const SizedBox(height: 20),
                                Row(children: [
                                  const SizedBox(width: 2),
                                  SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: const Color(0xFF9070D0))),
                                  const SizedBox(width: 10),
                                  Text('Generating questions from your flashcard…', style: TextStyle(fontSize: 13, color: _muted, fontWeight: FontWeight.w600)),
                                ]),
                                const SizedBox(height: 12),
                                // Skeleton placeholders
                                ...List.generate(3, (_) => Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: widget.isDark ? const Color(0xFF251E35) : const Color(0xFFF0EAF8),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                )),

                              ] else if (_mcqError != null) ...[
                                // Fallback: API failed, show original Forgot/Got it
                                const SizedBox(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: widget.isDark ? const Color(0xFF2A2010) : const Color(0xFFFFF8EE),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: widget.isDark ? const Color(0xFF504020) : const Color(0xFFF0DDB8)),
                                  ),
                                  child: Text('⚠️ $_mcqError', style: TextStyle(fontSize: 12, color: _muted)),
                                ),
                                const SizedBox(height: 16),
                                Text('HOW DID YOU DO?', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 1.0)),
                                const SizedBox(height: 10),
                                _forgotRememberedRow(nextForgot, nextRemember),

                              ] else if (_mcqs != null) ...[
                                // ── MCQ Quiz ──────────────────────────────
                                const SizedBox(height: 20),
                                _buildMcqQuestion(nextForgot, nextRemember),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ── MCQ question card ───────────────────────────────────────────────────────
  Widget _buildMcqQuestion(String nextForgot, String nextRemember) {
    final q = _mcqs![_currentQ];
    final total = _mcqs!.length;
    final isLast = _currentQ + 1 == total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Progress dots
        Row(children: [
          Text('QUESTION ${_currentQ + 1} OF $total',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 1.0)),
          const Spacer(),
          ...List.generate(total, (i) => Container(
            width: 7, height: 7,
            margin: const EdgeInsets.only(left: 5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < _currentQ
                  ? const Color(0xFF9070D0)
                  : i == _currentQ
                  ? const Color(0xFF9070D0).withOpacity(0.45)
                  : _border,
            ),
          )),
        ]),
        const SizedBox(height: 12),

        // Question text
        Text(q.question, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _txt, height: 1.5)),
        const SizedBox(height: 14),

        // Options A B C D
        ...q.options.asMap().entries.map((e) {
          final idx = e.key;
          final opt = e.value;
          final isSelected = _selectedAnswer == idx;
          final isCorrect  = idx == q.correct;

          Color bg, borderCol, textCol;
          if (!_answered) {
            bg = widget.isDark ? const Color(0xFF251E35) : const Color(0xFFF5F0FF);
            borderCol = widget.isDark ? const Color(0xFF3A2E55) : const Color(0xFFDDD0F0);
            textCol = _txt;
          } else if (isCorrect) {
            bg = widget.isDark ? const Color(0xFF182818) : const Color(0xFFEEF8EE);
            borderCol = const Color(0xFFC8E8C8);
            textCol = const Color(0xFF407040);
          } else if (isSelected) {
            bg = widget.isDark ? const Color(0xFF3A1818) : const Color(0xFFFCEEEE);
            borderCol = const Color(0xFFF0C8C8);
            textCol = const Color(0xFFC05050);
          } else {
            bg = widget.isDark ? const Color(0xFF1A1428) : const Color(0xFFFAF8FF);
            borderCol = _border;
            textCol = _muted;
          }

          return GestureDetector(
            onTap: () => _selectOption(idx),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: Border.all(color: borderCol, width: 1.5)),
              child: Row(children: [
                Container(
                  width: 26, height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _answered && isCorrect
                        ? const Color(0xFF407040)
                        : _answered && isSelected && !isCorrect
                        ? const Color(0xFFC05050)
                        : widget.isDark ? const Color(0xFF3A2E55) : const Color(0xFFE8E0F0),
                  ),
                  child: Center(child: Text(
                    _answered && isCorrect ? '✓' : _answered && isSelected && !isCorrect ? '✗' : String.fromCharCode(65 + idx),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900,
                        color: _answered && (isCorrect || isSelected) ? Colors.white : textCol),
                  )),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(opt, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: textCol, height: 1.4))),
              ]),
            ),
          );
        }),

        // Feedback + Next after answering
        if (_answered) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: _selectedAnswer == q.correct
                  ? (widget.isDark ? const Color(0xFF182818) : const Color(0xFFEEF8EE))
                  : (widget.isDark ? const Color(0xFF3A1818) : const Color(0xFFFCEEEE)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _selectedAnswer == q.correct ? const Color(0xFFC8E8C8) : const Color(0xFFF0C8C8)),
            ),
            child: Text(
              _selectedAnswer == q.correct ? '✅ Correct!' : '❌ Correct: ${q.options[q.correct]}',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                  color: _selectedAnswer == q.correct ? const Color(0xFF407040) : const Color(0xFFC05050)),
            ),
          ),
          const SizedBox(height: 14),
          // Last question → show remembered/forgot outcome buttons
          if (isLast) ...[
            Text('ALL DONE  •  $_correctCount / $total correct',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 1.0)),
            const SizedBox(height: 10),
            _forgotRememberedRow(nextForgot, nextRemember, autoResult: true),
          ] else
            GestureDetector(
              onTap: _nextQuestion,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(color: const Color(0xFF9070D0), borderRadius: BorderRadius.circular(14)),
                child: const Center(child: Text('Next →', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white))),
              ),
            ),
        ],
      ],
    );
  }

  // ── Original Forgot / Got it row ─────────────────────────────────────────────
  // autoResult: true → automatically call onRemembered/onForgot based on MCQ score
  Widget _forgotRememberedRow(String nextForgot, String nextRemember, {bool autoResult = false}) {
    final remembered = autoResult ? _correctCount >= ((_mcqs!.length * 2) / 3).ceil() : null;
    return Row(children: [
      Expanded(
        child: GestureDetector(
          onTap: () { HapticFeedback.mediumImpact(); widget.onForgot(); },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: widget.isDark ? const Color(0xFF3A1818) : const Color(0xFFFCEEEE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: widget.isDark ? const Color(0xFF602020) : const Color(0xFFF0C8C8)),
            ),
            child: Column(children: [
              Text(autoResult && remembered == false ? '😅 Forgot  (tap)' : '😅 Forgot',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFFC05050))),
              const SizedBox(height: 2),
              Text('Review in $nextForgot', style: const TextStyle(fontSize: 10, color: Color(0xFFC05050))),
            ]),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: GestureDetector(
          onTap: () { HapticFeedback.mediumImpact(); widget.onRemembered(); },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: widget.isDark ? const Color(0xFF182A18) : const Color(0xFFEEF8EE),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: widget.isDark ? const Color(0xFF205020) : const Color(0xFFC8E8C8)),
            ),
            child: Column(children: [
              Text(autoResult && remembered == true ? '🧠 Got it!  (tap)' : '🧠 Got it!',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF407040))),
              const SizedBox(height: 2),
              Text('Next in $nextRemember', style: const TextStyle(fontSize: 10, color: Color(0xFF407040))),
            ]),
          ),
        ),
      ),
    ]);
  }
}

// ─── Capture Screen ────────────────────────────────────────────────────────────
class CaptureScreen extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;
  final Function(Insight) onSave;
  final List<Insight> insights;
  const CaptureScreen({super.key, required this.themeMode, required this.onToggleTheme, required this.onSave, required this.insights});
  @override State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> with TickerProviderStateMixin {
  final _insightCtrl = TextEditingController();
  final _sourceCtrl = TextEditingController();
  final _insightFocus = FocusNode();
  final _sourceFocus = FocusNode();
  bool _spacedReminder = true;
  bool _isSaving = false;
  bool _showToast = false;
  bool _isAiLoading = false;
  late List<TopicItem> _topics;

  late AnimationController _toastCtrl;
  late Animation<Offset> _toastAnim;
  late AnimationController _saveCtrl;
  late Animation<double> _saveScale;

  bool get _isDark => widget.themeMode == ThemeMode.dark;

  Color get _bg      => _isDark ? const Color(0xFF0F0C1A) : const Color(0xFFFDF8F3);
  Color get _card    => _isDark ? const Color(0xFF1A1428) : Colors.white;
  Color get _border  => _isDark ? const Color(0xFF2E2545) : const Color(0xFFE8DDD4);
  Color get _txt     => _isDark ? const Color(0xFFEDE8F5) : const Color(0xFF2A1A0A);
  Color get _muted   => _isDark ? const Color(0xFF8A7AA0) : const Color(0xFF9A8A7A);
  Color get _hint    => _isDark ? const Color(0xFF5A4A70) : const Color(0xFFC4B4A4);
  Color get _saveBg  => _isDark ? const Color(0xFF7A60C0) : const Color(0xFFC8B4E8);
  Color get _saveTxt => _isDark ? const Color(0xFFEDE8F5) : const Color(0xFF4A3370);

  String get _selectedTopic =>
      _topics.firstWhere((t) => t.isSelected, orElse: () => _topics[0]).label;

  @override
  void initState() {
    super.initState();
    _topics = buildTopics();
    _toastCtrl = AnimationController(duration: const Duration(milliseconds: 450), vsync: this);
    _toastAnim = Tween<Offset>(begin: const Offset(0, 2), end: Offset.zero)
        .animate(CurvedAnimation(parent: _toastCtrl, curve: Curves.elasticOut));
    _saveCtrl = AnimationController(duration: const Duration(milliseconds: 140), vsync: this);
    _saveScale = Tween<double>(begin: 1.0, end: 0.93).animate(CurvedAnimation(parent: _saveCtrl, curve: Curves.easeInOut));
    _insightFocus.addListener(() => setState(() {}));
    _sourceFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _insightCtrl.dispose(); _sourceCtrl.dispose();
    _insightFocus.dispose(); _sourceFocus.dispose();
    _toastCtrl.dispose(); _saveCtrl.dispose();
    super.dispose();
  }

  void _selectTopic(int i) {
    HapticFeedback.lightImpact();
    setState(() { for (int j = 0; j < _topics.length; j++) _topics[j].isSelected = (j == i); });
  }

  void _aiExtract() async {
    setState(() => _isAiLoading = true);
    await Future.delayed(const Duration(milliseconds: 1100));
    const samples = [
      'Dopamine drives motivation to seek rewards, not the pleasure of receiving them.',
      'The peak-end rule: people judge experiences by their peak and the end, not the average.',
      'Spaced repetition beats massed practice by 200% for long-term retention.',
    ];
    final sample = samples[DateTime.now().millisecond % samples.length];
    setState(() { _insightCtrl.text = ''; _isAiLoading = false; });
    for (int i = 0; i < sample.length; i++) {
      await Future.delayed(const Duration(milliseconds: 22));
      if (mounted) setState(() {
        _insightCtrl.text = sample.substring(0, i + 1);
        _insightCtrl.selection = TextSelection.collapsed(offset: _insightCtrl.text.length);
      });
    }
  }

  Future<void> _handleSave() async {
    if (_insightCtrl.text.trim().isEmpty) { _insightFocus.requestFocus(); return; }
    HapticFeedback.mediumImpact();
    _saveCtrl.forward().then((_) => _saveCtrl.reverse());
    setState(() => _isSaving = true);
    await Future.delayed(const Duration(milliseconds: 700));
    final now = DateTime.now();
    widget.onSave(Insight(
      id: '${now.millisecondsSinceEpoch}',
      text: _insightCtrl.text.trim(),
      topic: _selectedTopic,
      source: _sourceCtrl.text.trim(),
      createdAt: now,
      lastReviewedAt: now,
      srLevel: 0,
      reviewCount: 0,
      spacedReminder: _spacedReminder,
    ));
    setState(() { _isSaving = false; _insightCtrl.clear(); _sourceCtrl.clear(); });
    _showToastMsg();
  }

  void _showToastMsg() {
    setState(() => _showToast = true);
    _toastCtrl.forward();
    Future.delayed(const Duration(milliseconds: 2800), () {
      if (mounted) _toastCtrl.reverse().then((_) { if (mounted) setState(() => _showToast = false); });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                _topBar(),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Left: main form
                      Expanded(
                        flex: 3,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 0, 8, 32),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _heroBanner(),
                              _label('Your insight'),
                              _insightBox(),
                              _aiChip(),
                              _label('Topic'),
                              _topicsWrap(),
                              _label('Source'),
                              _sourceBox(),
                              _label('Review schedule'),
                              _reminderRow(),
                              if (_spacedReminder) ...[const SizedBox(height: 8), _intervalsRow()],
                              const SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ),
                      // Right: previously captured flashcards
                      if (widget.insights.isNotEmpty)
                        SizedBox(
                          width: 130,
                          child: _CapturedSidebar(
                            insights: widget.insights,
                            isDark: _isDark,
                            card: _card,
                            border: _border,
                            txt: _txt,
                            muted: _muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_showToast) _toast(),
        ],
      ),
    );
  }

  Widget _topBar() => Container(
    color: _bg,
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
    child: Row(
      children: [
        _iconBtn(Icons.arrow_back_ios_new_rounded, () => Navigator.maybePop(context)),
        const Spacer(),
        Text('New Insight', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _txt)),
        const Spacer(),
        _iconBtn(_isDark ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded, () { HapticFeedback.lightImpact(); widget.onToggleTheme(); }),
        const SizedBox(width: 8),
        ScaleTransition(
          scale: _saveScale,
          child: GestureDetector(
            onTap: _isSaving ? null : _handleSave,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(color: _isSaving ? _saveBg.withOpacity(0.6) : _saveBg, borderRadius: BorderRadius.circular(20)),
              child: _isSaving
                  ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: _saveTxt))
                  : Text('Save', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: _saveTxt)),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _iconBtn(IconData icon, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 36, height: 36,
      decoration: BoxDecoration(color: _isDark ? const Color(0xFF2E2545) : const Color(0xFFF0E8DF), shape: BoxShape.circle),
      child: Icon(icon, size: 17, color: _muted),
    ),
  );

  Widget _heroBanner() => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16, top: 4),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: _isDark ? [const Color(0xFF2E2050), const Color(0xFF1A2A45)] : [const Color(0xFFE8D5F5), const Color(0xFFD5E8F5)],
        begin: Alignment.topLeft, end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("TODAY'S CAPTURE", style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _isDark ? const Color(0xFF9A80D0) : const Color(0xFF8A70B0), letterSpacing: 1.0)),
        const SizedBox(height: 3),
        Text("What's the one thing\nworth remembering? 🌱", style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _isDark ? const Color(0xFFD0C0F0) : const Color(0xFF4A3A6A), height: 1.4)),
      ],
    ),
  );

  Widget _label(String s) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 7),
    child: Text(s.toUpperCase(), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.8)),
  );

  Widget _insightBox() {
    final focused = _insightFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: _card, borderRadius: BorderRadius.circular(16),
        border: Border.all(color: focused ? const Color(0xFF9070D0) : _border, width: 1.5),
      ),
      child: Stack(
        children: [
          TextField(
            controller: _insightCtrl, focusNode: _insightFocus,
            maxLength: 140, maxLines: 4, minLines: 3,
            onChanged: (_) => setState(() {}),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: _txt, height: 1.6),
            decoration: InputDecoration(
              hintText: 'e.g. Sleep before midnight doubles memory consolidation...',
              hintStyle: TextStyle(color: _hint, fontSize: 13, fontWeight: FontWeight.w400),
              border: InputBorder.none, contentPadding: const EdgeInsets.fromLTRB(14, 12, 14, 28), counterText: '',
            ),
          ),
          Positioned(
            bottom: 8, right: 12,
            child: Text('${_insightCtrl.text.length}/140', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _insightCtrl.text.length > 120 ? const Color(0xFFC87070) : _hint)),
          ),
        ],
      ),
    );
  }

  Widget _aiChip() => GestureDetector(
    onTap: _isAiLoading ? null : _aiExtract,
    child: Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF182810) : const Color(0xFFEEF5E8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _isDark ? const Color(0xFF304820) : const Color(0xFFC8DDB8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AiPulseDot(isLoading: _isAiLoading),
          const SizedBox(width: 7),
          Text(_isAiLoading ? 'Extracting...' : '✨ AI extract', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _isDark ? const Color(0xFF90C870) : const Color(0xFF4A7030))),
        ],
      ),
    ),
  );

  Widget _topicsWrap() => Wrap(
    spacing: 7, runSpacing: 7,
    children: [
      ..._topics.asMap().entries.map((e) {
        final t = e.value;
        return GestureDetector(
          onTap: () => _selectTopic(e.key),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: t.isSelected ? t.sel : t.bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.isSelected ? t.sel : t.border, width: 1.5),
            ),
            child: Text(t.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: t.isSelected ? t.selText : t.text)),
          ),
        );
      }),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: _border, width: 1.5)),
        child: Text('+ Add', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _muted)),
      ),
    ],
  );

  Widget _sourceBox() {
    final focused = _sourceFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _card, borderRadius: BorderRadius.circular(16),
        border: Border.all(color: focused ? const Color(0xFF7090D0) : _border, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(color: _isDark ? const Color(0xFF1E2A40) : const Color(0xFFE8F0FC), borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.link_rounded, size: 17, color: _isDark ? const Color(0xFF7090D0) : const Color(0xFF3050A0)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _sourceCtrl, focusNode: _sourceFocus,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _txt),
              decoration: InputDecoration(
                hintText: 'Article or URL (optional)',
                hintStyle: TextStyle(color: _hint, fontSize: 13),
                border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reminderRow() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: _isDark ? const Color(0xFF2A2010) : const Color(0xFFFFF8EE),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _isDark ? const Color(0xFF504020) : const Color(0xFFF0DDB8), width: 1.5),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Adaptive reminders', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _isDark ? const Color(0xFFD0A060) : const Color(0xFF6A4A20))),
              Text('Adjusts based on your recall', style: TextStyle(fontSize: 11, color: _isDark ? const Color(0xFF907050) : const Color(0xFFA08060))),
            ],
          ),
        ),
        _Toggle(on: _spacedReminder, onToggle: () { HapticFeedback.lightImpact(); setState(() => _spacedReminder = !_spacedReminder); }, isDark: _isDark),
      ],
    ),
  );

  Widget _intervalsRow() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text('PROTOTYPE INTERVALS', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.7)),
      ),
      Wrap(
        spacing: 5, runSpacing: 5,
        children: kSRLabels.map((l) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _isDark ? const Color(0xFF2A2010) : const Color(0xFFFDF0E0),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _isDark ? const Color(0xFF504020) : const Color(0xFFF0D8B0)),
          ),
          child: Text(l, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _isDark ? const Color(0xFFD0A060) : const Color(0xFF906030))),
        )).toList(),
      ),
      const SizedBox(height: 6),
      Text('Remember → longer gap  ·  Forgot → shorter gap', style: TextStyle(fontSize: 10, color: _muted)),
    ],
  );

  Widget _toast() => Positioned(
    bottom: 24, left: 0, right: 0,
    child: SlideTransition(
      position: _toastAnim,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: _isDark ? const Color(0xFF2A5018) : const Color(0xFF4A7030),
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('🌱', style: TextStyle(fontSize: 15)),
              SizedBox(width: 8),
              Text('Planted! First review in 30s', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    ),
  );
}

// ─── Captured Sidebar (right panel on Capture tab) ─────────────────────────────
class _CapturedSidebar extends StatefulWidget {
  final List<Insight> insights;
  final bool isDark;
  final Color card, border, txt, muted;
  const _CapturedSidebar({required this.insights, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});
  @override State<_CapturedSidebar> createState() => _CapturedSidebarState();
}

class _CapturedSidebarState extends State<_CapturedSidebar> {
  late Timer _ticker;
  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() {}); });
  }
  @override void dispose() { _ticker.cancel(); super.dispose(); }

  String _countdownLabel(Insight ins) {
    final due = srDueIn(ins);
    if (due == Duration.zero) return '🔔 DUE';
    final s = due.inSeconds;
    if (s < 60) return '${s}s';
    if (s < 3600) return '${s ~/ 60}m ${s % 60}s';
    if (s < 86400) return '${s ~/ 3600}h ${(s % 3600) ~/ 60}m';
    return '${s ~/ 86400}d';
  }

  @override
  Widget build(BuildContext context) {
    final recent = widget.insights.reversed.take(20).toList();
    return Container(
      margin: const EdgeInsets.only(top: 4, right: 8, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 14, 0, 8),
            child: Text('CAPTURED', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: widget.muted, letterSpacing: 0.8)),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: recent.length,
              separatorBuilder: (_, __) => const SizedBox(height: 7),
              itemBuilder: (_, i) {
                final ins = recent[i];
                final due = srDueIn(ins);
                final isDue = due == Duration.zero;
                final accent = topicAccent(ins.topic);
                return Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: widget.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDue ? const Color(0xFFC07070) : widget.border, width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(width: 5, height: 5, decoration: BoxDecoration(color: accent, shape: BoxShape.circle)),
                          const SizedBox(width: 4),
                          Expanded(child: Text(ins.topic, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF9070D0)), overflow: TextOverflow.ellipsis)),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(ins.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: widget.txt, height: 1.4)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(child: Text(_countdownLabel(ins), style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: isDue ? const Color(0xFFC07070) : widget.muted))),
                          Text('L${ins.srLevel + 1}', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: widget.muted)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: (ins.srLevel + 1) / kSRIntervals.length,
                          minHeight: 3,
                          backgroundColor: widget.isDark ? const Color(0xFF2E2545) : const Color(0xFFE8DDD4),
                          valueColor: AlwaysStoppedAnimation(isDue ? const Color(0xFFC07070) : const Color(0xFF9070D0)),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Calendar Tab ──────────────────────────────────────────────────────────────
class CalendarTab extends StatefulWidget {
  final ThemeMode themeMode;
  final List<Insight> insights;
  const CalendarTab({super.key, required this.themeMode, required this.insights});
  @override State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  late int _year, _month;
  static const _monthNames = ['January','February','March','April','May','June','July','August','September','October','November','December'];
  static const _weekDays = ['Su','Mo','Tu','We','Th','Fr','Sa'];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year; _month = now.month;
  }

  bool get _isDark => widget.themeMode == ThemeMode.dark;
  Color get _bg     => _isDark ? const Color(0xFF0F0C1A) : const Color(0xFFFDF8F3);
  Color get _card   => _isDark ? const Color(0xFF1A1428) : Colors.white;
  Color get _border => _isDark ? const Color(0xFF2E2545) : const Color(0xFFE8DDD4);
  Color get _txt    => _isDark ? const Color(0xFFEDE8F5) : const Color(0xFF2A1A0A);
  Color get _muted  => _isDark ? const Color(0xFF8A7AA0) : const Color(0xFF9A8A7A);

  void _prev() => setState(() { if (_month == 1) { _month = 12; _year--; } else _month--; });
  void _next() => setState(() { if (_month == 12) { _month = 1; _year++; } else _month++; });

  List<Insight> _dayInsights(int day) => widget.insights.where((i) =>
  i.createdAt.year == _year && i.createdAt.month == _month && i.createdAt.day == day
  ).toList();

  void _onDayTap(int day) {
    final list = _dayInsights(day);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _FlashcardDrawer(
        date: DateTime(_year, _month, day),
        insights: list,
        isDark: _isDark,
        card: _card, border: _border, txt: _txt, muted: _muted, bg: _bg,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final firstWeekday = DateTime(_year, _month, 1).weekday % 7;
    final daysInMonth = DateUtils.getDaysInMonth(_year, _month);

    final daysWithInsights = <int>{};
    for (final ins in widget.insights) {
      if (ins.createdAt.year == _year && ins.createdAt.month == _month) {
        daysWithInsights.add(ins.createdAt.day);
      }
    }

    // Stats
    final monthInsights = widget.insights.where((i) => i.createdAt.year == _year && i.createdAt.month == _month).length;
    final totalInsights = widget.insights.length;
    final dueNow = widget.insights.where((i) => srDueIn(i) == Duration.zero).length;

    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Calculate calendar cell size to perfectly fit the screen
            final availableWidth = constraints.maxWidth - 32; // 16px padding each side
            final cellSize = availableWidth / 7;
            final totalRows = ((firstWeekday + daysInMonth) / 7).ceil();
            final calendarHeight = totalRows * cellSize + totalRows * 4.0;

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Header ──────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Text('Growth Calendar', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _txt)),
                  ),
                  const SizedBox(height: 12),

                  // ── Stats ───────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        _StatChip(label: 'This month', value: '$monthInsights', emoji: '💡', isDark: _isDark, card: _card, border: _border, txt: _txt, muted: _muted),
                        const SizedBox(width: 8),
                        _StatChip(label: 'Total', value: '$totalInsights', emoji: '🌱', isDark: _isDark, card: _card, border: _border, txt: _txt, muted: _muted),
                        const SizedBox(width: 8),
                        _StatChip(label: 'Due now', value: '$dueNow', emoji: '🔔', isDark: _isDark, card: _card, border: _border, txt: _txt, muted: _muted, highlight: dueNow > 0),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Month navigator ──────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _NavBtn(icon: Icons.chevron_left_rounded, onTap: _prev, isDark: _isDark, card: _card, border: _border, txt: _txt),
                        Text('${_monthNames[_month - 1]} $_year', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _txt)),
                        _NavBtn(icon: Icons.chevron_right_rounded, onTap: _next, isDark: _isDark, card: _card, border: _border, txt: _txt),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Weekday headers ──────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: _weekDays.map((d) => Expanded(
                        child: Center(child: Text(d, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.5))),
                      )).toList(),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // ── Calendar grid — fixed, no overflow ─────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SizedBox(
                      height: calendarHeight,
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          childAspectRatio: 1,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 4,
                        ),
                        itemCount: firstWeekday + daysInMonth,
                        itemBuilder: (context, index) {
                          if (index < firstWeekday) return const SizedBox();
                          final day = index - firstWeekday + 1;
                          final isToday = now.year == _year && now.month == _month && now.day == day;
                          final count = _dayInsights(day).length;
                          final hasDot = daysWithInsights.contains(day);
                          return _DayCell(
                            day: day, isToday: isToday, hasDot: hasDot,
                            dotCount: count, isDark: _isDark, txt: _txt,
                            onTap: () => _onDayTap(day),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // ── Legend ───────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF9070D0), shape: BoxShape.circle)),
                        const SizedBox(width: 6),
                        Text('Has insights — tap to view', style: TextStyle(fontSize: 11, color: _muted, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Upcoming reviews list ─────────────────────────
                  if (widget.insights.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                      child: Text('UPCOMING REVIEWS', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _muted, letterSpacing: 0.8)),
                    ),
                    ..._upcomingReviews(),
                  ],

                  const SizedBox(height: 80),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _upcomingReviews() {
    final sorted = [...widget.insights]
      ..sort((a, b) => srDueIn(a).compareTo(srDueIn(b)));
    return sorted.take(5).map((ins) {
      final due = srDueIn(ins);
      final isDue = due == Duration.zero;
      final accent = topicAccent(ins.topic);
      String dueLabel;
      if (isDue) {
        dueLabel = 'Due now';
      } else {
        final s = due.inSeconds;
        if (s < 60) dueLabel = 'in ${s}s';
        else if (s < 3600) dueLabel = 'in ${s ~/ 60}m';
        else if (s < 86400) dueLabel = 'in ${s ~/ 3600}h';
        else dueLabel = 'in ${s ~/ 86400}d';
      }
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: isDue ? const Color(0xFFC07070) : _border),
        ),
        child: Row(
          children: [
            Container(
              width: 4, height: 40,
              decoration: BoxDecoration(color: isDue ? const Color(0xFFC07070) : accent, borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ins.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: _txt)),
                  const SizedBox(height: 3),
                  Text('${ins.topic} · Level ${ins.srLevel + 1}', style: TextStyle(fontSize: 11, color: _muted)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isDue ? const Color(0xFFFCEEEE) : (_isDark ? const Color(0xFF2A1E40) : const Color(0xFFF0E8FA)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(dueLabel, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: isDue ? const Color(0xFFC05050) : const Color(0xFF9070D0))),
            ),
          ],
        ),
      );
    }).toList();
  }
}

// ─── Stat Chip ─────────────────────────────────────────────────────────────────
class _StatChip extends StatelessWidget {
  final String label, value, emoji;
  final bool isDark, highlight;
  final Color card, border, txt, muted;
  const _StatChip({required this.label, required this.value, required this.emoji, required this.isDark, required this.card, required this.border, required this.txt, required this.muted, this.highlight = false});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: highlight ? (isDark ? const Color(0xFF3A1818) : const Color(0xFFFCEEEE)) : card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: highlight ? const Color(0xFFC07070) : border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: highlight ? const Color(0xFFC05050) : txt)),
          Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: muted)),
        ],
      ),
    ),
  );
}

// ─── Nav Button ────────────────────────────────────────────────────────────────
class _NavBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool isDark;
  final Color card, border, txt;
  const _NavBtn({required this.icon, required this.onTap, required this.isDark, required this.card, required this.border, required this.txt});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 34, height: 34,
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(10), border: Border.all(color: border)),
      child: Icon(icon, size: 22, color: txt),
    ),
  );
}

// ─── Day Cell ──────────────────────────────────────────────────────────────────
class _DayCell extends StatelessWidget {
  final int day, dotCount;
  final bool isToday, hasDot, isDark;
  final Color txt;
  final VoidCallback onTap;
  const _DayCell({required this.day, required this.isToday, required this.hasDot, required this.dotCount, required this.isDark, required this.txt, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () { HapticFeedback.selectionClick(); onTap(); },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        color: isToday ? const Color(0xFFC8B4E8) : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text('$day', style: TextStyle(fontSize: 13, fontWeight: isToday ? FontWeight.w900 : FontWeight.w600, color: isToday ? const Color(0xFF4A3370) : txt)),
          if (hasDot)
            Positioned(
              bottom: 3,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(dotCount.clamp(1, 3), (_) => Container(
                  width: 4, height: 4,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: isToday ? const Color(0xFF4A3370) : const Color(0xFF9070D0),
                    shape: BoxShape.circle,
                  ),
                )),
              ),
            ),
        ],
      ),
    ),
  );
}

// ─── Flashcard Drawer ──────────────────────────────────────────────────────────
class _FlashcardDrawer extends StatelessWidget {
  final DateTime date;
  final List<Insight> insights;
  final bool isDark;
  final Color card, border, txt, muted, bg;
  const _FlashcardDrawer({required this.date, required this.insights, required this.isDark, required this.card, required this.border, required this.txt, required this.muted, required this.bg});

  static const _months = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  static const _days   = ['','Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];

  @override
  Widget build(BuildContext context) {
    final dateStr = '${_days[date.weekday]}, ${date.day} ${_months[date.month - 1]} ${date.year}';
    return Container(
      decoration: BoxDecoration(color: bg, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 38, height: 4, margin: const EdgeInsets.symmetric(vertical: 12), decoration: BoxDecoration(color: border, borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Text(dateStr, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: txt)),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xFFC8B4E8).withOpacity(0.22), borderRadius: BorderRadius.circular(10)),
                  child: Text('${insights.length} insight${insights.length == 1 ? '' : 's'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF9070D0))),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.55),
            child: insights.isEmpty
                ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Column(children: [
                const Text('🌾', style: TextStyle(fontSize: 34)),
                const SizedBox(height: 10),
                Text('No insights on this day', style: TextStyle(color: muted, fontSize: 14, fontWeight: FontWeight.w600)),
              ]),
            )
                : ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              itemCount: insights.length,
              itemBuilder: (_, i) => _FlashCard(insight: insights[i], isDark: isDark, card: card, border: border, txt: txt, muted: muted),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Flashcard ─────────────────────────────────────────────────────────────────
class _FlashCard extends StatelessWidget {
  final Insight insight;
  final bool isDark;
  final Color card, border, txt, muted;
  const _FlashCard({required this.insight, required this.isDark, required this.card, required this.border, required this.txt, required this.muted});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final reviewDates = kSRIntervals.map((s) => insight.createdAt.add(Duration(seconds: s))).toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: card, borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
        boxShadow: isDark ? [] : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFFC8B4E8).withOpacity(isDark ? 0.18 : 0.28), borderRadius: BorderRadius.circular(7)),
                child: Text(insight.topic, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF9070D0), letterSpacing: 0.3)),
              ),
              const Spacer(),
              Text('L${insight.srLevel + 1} · ×${insight.reviewCount}', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: muted)),
            ],
          ),
          const SizedBox(height: 10),
          Text(insight.text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: txt, height: 1.5)),
          if (insight.source.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(children: [
              Icon(Icons.link_rounded, size: 12, color: muted),
              const SizedBox(width: 4),
              Expanded(child: Text(insight.source, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: muted))),
            ]),
          ],
          const SizedBox(height: 12),
          Text('REVIEW SCHEDULE', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: muted, letterSpacing: 0.8)),
          const SizedBox(height: 7),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(reviewDates.length, (i) {
                final rd = reviewDates[i];
                final isPast = rd.isBefore(now);
                return Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isPast
                        ? (isDark ? const Color(0xFF182818) : const Color(0xFFE8F5E8))
                        : (isDark ? const Color(0xFF182038) : const Color(0xFFE8F0FC)),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: isPast
                          ? (isDark ? const Color(0xFF203820) : const Color(0xFFB8E0C0))
                          : (isDark ? const Color(0xFF203050) : const Color(0xFFB8CEF0)),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (isPast) const Text('✓ ', style: TextStyle(fontSize: 9, color: Color(0xFF407040))),
                      Text(kSRLabels[i], style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: isPast ? const Color(0xFF407040) : const Color(0xFF3050A0))),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Toggle ────────────────────────────────────────────────────────────────────
class _Toggle extends StatelessWidget {
  final bool on, isDark;
  final VoidCallback onToggle;
  const _Toggle({required this.on, required this.onToggle, required this.isDark});
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onToggle,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 42, height: 23,
      decoration: BoxDecoration(
        color: on ? (isDark ? const Color(0xFFB07820) : const Color(0xFFE8A840)) : (isDark ? const Color(0xFF3A2A1A) : const Color(0xFFE0D0B0)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 200),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(width: 19, height: 19, margin: const EdgeInsets.all(2), decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle)),
      ),
    ),
  );
}

// ─── AI Pulse Dot ──────────────────────────────────────────────────────────────
class _AiPulseDot extends StatefulWidget {
  final bool isLoading;
  const _AiPulseDot({required this.isLoading});
  @override State<_AiPulseDot> createState() => _AiPulseDotState();
}

class _AiPulseDotState extends State<_AiPulseDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(duration: const Duration(milliseconds: 1100), vsync: this)..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.4, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }
  @override void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _anim,
    builder: (_, __) => Opacity(
      opacity: _anim.value,
      child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: Color(0xFF7AB050), shape: BoxShape.circle)),
    ),
  );
}