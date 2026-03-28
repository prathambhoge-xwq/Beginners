import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const KnowledgeApp());
}

class KnowledgeApp extends StatefulWidget {
  const KnowledgeApp({super.key});

  @override
  State<KnowledgeApp> createState() => _KnowledgeAppState();
}

class _KnowledgeAppState extends State<KnowledgeApp> {
  ThemeMode _themeMode = ThemeMode.light;

  void _toggleTheme() {
    setState(() {
      _themeMode =
      _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Knowledge Garden',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        fontFamily: 'Nunito',
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFFDF8F3),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC8B4E8),
          background: const Color(0xFFFDF8F3),
        ),
      ),
      darkTheme: ThemeData(
        fontFamily: 'Nunito',
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF1A1625),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC8B4E8),
          brightness: Brightness.dark,
          background: const Color(0xFF1A1625),
        ),
      ),
      home: CaptureScreen(onToggleTheme: _toggleTheme, themeMode: _themeMode),
    );
  }
}

// ─── Data Model ───────────────────────────────────────────────────────────────

class Insight {
  final String id;
  final String text;
  final String topic;
  final String topicColor;
  final String source;
  final DateTime createdAt;
  final DateTime nextReview;
  final int intervalStep;
  final bool spacedReminder;

  const Insight({
    required this.id,
    required this.text,
    required this.topic,
    required this.topicColor,
    required this.source,
    required this.createdAt,
    required this.nextReview,
    required this.intervalStep,
    required this.spacedReminder,
  });
}

// ─── Topic Model ──────────────────────────────────────────────────────────────

class TopicItem {
  final String label;
  final Color bgColor;
  final Color selectedBg;
  final Color textColor;
  final Color selectedText;
  final Color borderColor;
  bool isSelected;

  TopicItem({
    required this.label,
    required this.bgColor,
    required this.selectedBg,
    required this.textColor,
    required this.selectedText,
    required this.borderColor,
    this.isSelected = false,
  });
}

// ─── Capture Screen ───────────────────────────────────────────────────────────

class CaptureScreen extends StatefulWidget {
  final VoidCallback onToggleTheme;
  final ThemeMode themeMode;

  const CaptureScreen({
    super.key,
    required this.onToggleTheme,
    required this.themeMode,
  });

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen>
    with TickerProviderStateMixin {
  final TextEditingController _insightController = TextEditingController();
  final TextEditingController _sourceController = TextEditingController();
  final FocusNode _insightFocus = FocusNode();
  final FocusNode _sourceFocus = FocusNode();

  bool _spacedReminder = true;
  bool _isSaving = false;
  bool _showToast = false;
  bool _isAiLoading = false;

  late AnimationController _toastController;
  late Animation<Offset> _toastAnimation;
  late AnimationController _saveController;
  late Animation<double> _saveScale;

  final List<int> _intervals = [1, 3, 7, 14, 30];

  bool get _isDark => widget.themeMode == ThemeMode.dark;

  // ── Dynamic color helpers ──────────────────────────────────────────────────

  Color get _bgColor => _isDark ? const Color(0xFF1A1625) : const Color(0xFFFDF8F3);
  Color get _cardColor => _isDark ? const Color(0xFF251E35) : Colors.white;
  Color get _borderColor => _isDark ? const Color(0xFF3A3050) : const Color(0xFFE8DDD4);
  Color get _textPrimary => _isDark ? const Color(0xFFEDE8F5) : const Color(0xFF4A3A2A);
  Color get _textSecondary => _isDark ? const Color(0xFFAA9AC0) : const Color(0xFF9A8A7A);
  Color get _textHint => _isDark ? const Color(0xFF6A5A80) : const Color(0xFFC4B4A4);
  Color get _topBarBg => _isDark ? const Color(0xFF201830) : const Color(0xFFFDF8F3);
  Color get _backBtnBg => _isDark ? const Color(0xFF2E2545) : const Color(0xFFF0E8DF);
  Color get _backBtnIcon => _isDark ? const Color(0xFFAA9AC0) : const Color(0xFF7A6A5A);
  Color get _saveBtnBg => _isDark ? const Color(0xFF7A60C0) : const Color(0xFFC8B4E8);
  Color get _saveBtnText => _isDark ? const Color(0xFFEDE8F5) : const Color(0xFF4A3370);
  Color get _heroBannerStart => _isDark ? const Color(0xFF2E2050) : const Color(0xFFE8D5F5);
  Color get _heroBannerEnd => _isDark ? const Color(0xFF1A2A45) : const Color(0xFFD5E8F5);
  Color get _heroBannerLabel => _isDark ? const Color(0xFF9A80D0) : const Color(0xFF8A70B0);
  Color get _heroBannerTitle => _isDark ? const Color(0xFFD0C0F0) : const Color(0xFF4A3A6A);
  Color get _reminderBg => _isDark ? const Color(0xFF2A2010) : const Color(0xFFFFF8EE);
  Color get _reminderBorder => _isDark ? const Color(0xFF504020) : const Color(0xFFF0DDB8);
  Color get _reminderTitle => _isDark ? const Color(0xFFD0A060) : const Color(0xFF6A4A20);
  Color get _reminderSub => _isDark ? const Color(0xFF907050) : const Color(0xFFA08060);
  Color get _intervalBg => _isDark ? const Color(0xFF2A2010) : const Color(0xFFFDF0E0);
  Color get _intervalBorder => _isDark ? const Color(0xFF504020) : const Color(0xFFF0D8B0);
  Color get _intervalText => _isDark ? const Color(0xFFD0A060) : const Color(0xFF906030);
  Color get _sourceBg => _isDark ? const Color(0xFF1E2A40) : const Color(0xFFE8F0FC);
  Color get _sourceIcon => _isDark ? const Color(0xFF7090D0) : const Color(0xFF3050A0);
  Color get _themeBtnBg => _isDark ? const Color(0xFF2E2545) : const Color(0xFFF0E8DF);
  Color get _themeBtnIcon => _isDark ? const Color(0xFFD0C0F0) : const Color(0xFF7A6A5A);

  List<TopicItem> get _topics => _isDark ? _darkTopics : _lightTopics;

  final List<TopicItem> _lightTopics = [
    TopicItem(label: 'Psychology', bgColor: const Color(0xFFF0E8F8), selectedBg: const Color(0xFFC8B4E8), textColor: const Color(0xFF7050A0), selectedText: const Color(0xFF4A2880), borderColor: const Color(0xFFE0D0F0)),
    TopicItem(label: 'Marketing', bgColor: const Color(0xFFFCE8F0), selectedBg: const Color(0xFFF0B8D0), textColor: const Color(0xFFA03060), selectedText: const Color(0xFF700040), borderColor: const Color(0xFFF0C8D8), isSelected: true),
    TopicItem(label: 'Tech', bgColor: const Color(0xFFE8F0FC), selectedBg: const Color(0xFFB8CEF0), textColor: const Color(0xFF3050A0), selectedText: const Color(0xFF103080), borderColor: const Color(0xFFC8D8F0)),
    TopicItem(label: 'Health', bgColor: const Color(0xFFE8F5E8), selectedBg: const Color(0xFFB8E0C0), textColor: const Color(0xFF307050), selectedText: const Color(0xFF105030), borderColor: const Color(0xFFC8E0C8)),
    TopicItem(label: 'Finance', bgColor: const Color(0xFFFDF0E0), selectedBg: const Color(0xFFF8D8A0), textColor: const Color(0xFF906030), selectedText: const Color(0xFF704010), borderColor: const Color(0xFFF0D8B0)),
    TopicItem(label: 'Design', bgColor: const Color(0xFFE8F5F5), selectedBg: const Color(0xFFA8D8D8), textColor: const Color(0xFF207080), selectedText: const Color(0xFF005060), borderColor: const Color(0xFFB8E0E0)),
  ];

  final List<TopicItem> _darkTopics = [
    TopicItem(label: 'Psychology', bgColor: const Color(0xFF2A1E40), selectedBg: const Color(0xFF5A40A0), textColor: const Color(0xFFB090E0), selectedText: const Color(0xFFE0D0FF), borderColor: const Color(0xFF3A2A58)),
    TopicItem(label: 'Marketing', bgColor: const Color(0xFF3A1828), selectedBg: const Color(0xFF903060), textColor: const Color(0xFFE090B0), selectedText: const Color(0xFFFFD0E8), borderColor: const Color(0xFF502038), isSelected: true),
    TopicItem(label: 'Tech', bgColor: const Color(0xFF182038), selectedBg: const Color(0xFF305098), textColor: const Color(0xFF90B0E0), selectedText: const Color(0xFFD0E0FF), borderColor: const Color(0xFF203050)),
    TopicItem(label: 'Health', bgColor: const Color(0xFF182818), selectedBg: const Color(0xFF306830), textColor: const Color(0xFF90C890), selectedText: const Color(0xFFD0FFD0), borderColor: const Color(0xFF203820)),
    TopicItem(label: 'Finance', bgColor: const Color(0xFF302010), selectedBg: const Color(0xFF806020), textColor: const Color(0xFFD0A060), selectedText: const Color(0xFFFFE0A0), borderColor: const Color(0xFF483018)),
    TopicItem(label: 'Design', bgColor: const Color(0xFF102828), selectedBg: const Color(0xFF207070), textColor: const Color(0xFF70C0C0), selectedText: const Color(0xFFC0FFFF), borderColor: const Color(0xFF183838)),
  ];

  @override
  void initState() {
    super.initState();

    _toastController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _toastAnimation = Tween<Offset>(
      begin: const Offset(0, 1.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _toastController, curve: Curves.elasticOut));

    _saveController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _saveScale = Tween<double>(begin: 1.0, end: 0.94).animate(
      CurvedAnimation(parent: _saveController, curve: Curves.easeInOut),
    );

    _insightFocus.addListener(() => setState(() {}));
    _sourceFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _insightController.dispose();
    _sourceController.dispose();
    _insightFocus.dispose();
    _sourceFocus.dispose();
    _toastController.dispose();
    _saveController.dispose();
    super.dispose();
  }

  void _selectTopic(int index) {
    HapticFeedback.lightImpact();
    setState(() {
      for (int i = 0; i < _topics.length; i++) {
        _topics[i].isSelected = (i == index);
      }
    });
  }

  void _aiExtract() async {
    setState(() => _isAiLoading = true);
    await Future.delayed(const Duration(milliseconds: 1200));
    const sample = 'Dopamine drives the motivation to seek rewards, not the pleasure of receiving them.';
    setState(() {
      _insightController.text = '';
      _isAiLoading = false;
    });
    for (int i = 0; i < sample.length; i++) {
      await Future.delayed(const Duration(milliseconds: 25));
      if (mounted) {
        setState(() {
          _insightController.text = sample.substring(0, i + 1);
          _insightController.selection = TextSelection.fromPosition(
            TextPosition(offset: _insightController.text.length),
          );
        });
      }
    }
  }

  Future<void> _handleSave() async {
    if (_insightController.text.trim().isEmpty) {
      _insightFocus.requestFocus();
      return;
    }
    HapticFeedback.mediumImpact();
    _saveController.forward().then((_) => _saveController.reverse());
    setState(() => _isSaving = true);
    await Future.delayed(const Duration(milliseconds: 900));
    setState(() => _isSaving = false);
    _showToastMessage();
  }

  void _showToastMessage() {
    setState(() => _showToast = true);
    _toastController.forward();
    Future.delayed(const Duration(milliseconds: 2800), () {
      if (mounted) {
        _toastController.reverse().then((_) {
          if (mounted) setState(() => _showToast = false);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeroBanner(),
                        _buildSectionLabel('Your insight'),
                        _buildInsightBox(),
                        _buildAiChip(),
                        _buildSectionLabel('Topic'),
                        _buildTopicsGrid(),
                        _buildSectionLabel('Source'),
                        _buildSourceBox(),
                        _buildSectionLabel('Review schedule'),
                        _buildReminderRow(),
                        if (_spacedReminder) ...[
                          const SizedBox(height: 10),
                          _buildIntervalsRow(),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_showToast) _buildToast(),
        ],
      ),
    );
  }

  // ── Top Bar ────────────────────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Container(
      color: _topBarBg,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          _buildBackButton(),
          const Spacer(),
          Text(
            'New Insight',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: _textPrimary,
              letterSpacing: -0.2,
            ),
          ),
          const Spacer(),
          // Theme toggle button
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              widget.onToggleTheme();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 36,
              height: 36,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: _themeBtnBg,
                shape: BoxShape.circle,
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  _isDark ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                  key: ValueKey(_isDark),
                  size: 18,
                  color: _themeBtnIcon,
                ),
              ),
            ),
          ),
          _buildSaveButton(),
        ],
      ),
    );
  }

  Widget _buildBackButton() {
    return GestureDetector(
      onTap: () => Navigator.maybePop(context),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: _backBtnBg,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 16,
          color: _backBtnIcon,
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return ScaleTransition(
      scale: _saveScale,
      child: GestureDetector(
        onTap: _isSaving ? null : _handleSave,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
          decoration: BoxDecoration(
            color: _isSaving
                ? _saveBtnBg.withOpacity(0.7)
                : _saveBtnBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: _isSaving
              ? SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: _saveBtnText,
            ),
          )
              : Text(
            'Save',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _saveBtnText,
            ),
          ),
        ),
      ),
    );
  }

  // ── Hero Banner ────────────────────────────────────────────────────────────

  Widget _buildHeroBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_heroBannerStart, _heroBannerEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -10,
            top: -10,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(_isDark ? 0.06 : 0.3),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "TODAY'S CAPTURE",
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _heroBannerLabel,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "What's the one thing worth remembering? 🌱",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: _heroBannerTitle,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Section Label ──────────────────────────────────────────────────────────

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _textSecondary,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  // ── Insight Box ────────────────────────────────────────────────────────────

  Widget _buildInsightBox() {
    final isFocused = _insightFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isFocused
              ? (_isDark ? const Color(0xFF9070D0) : const Color(0xFFC8B4E8))
              : _borderColor,
          width: 1.5,
        ),
      ),
      child: Stack(
        children: [
          TextField(
            controller: _insightController,
            focusNode: _insightFocus,
            maxLength: 140,
            maxLines: 4,
            minLines: 3,
            onChanged: (_) => setState(() {}),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: _textPrimary,
              height: 1.6,
            ),
            decoration: InputDecoration(
              hintText: 'e.g. Sleep before midnight doubles memory consolidation...',
              hintStyle: TextStyle(
                color: _textHint,
                fontSize: 15,
                fontWeight: FontWeight.w400,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              counterText: '',
            ),
          ),
          Positioned(
            bottom: 10,
            right: 14,
            child: Text(
              '${_insightController.text.length} / 140',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _insightController.text.length > 120
                    ? const Color(0xFFC87070)
                    : _textHint,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── AI Chip ────────────────────────────────────────────────────────────────

  Widget _buildAiChip() {
    return GestureDetector(
      onTap: _isAiLoading ? null : _aiExtract,
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF182810) : const Color(0xFFEEF5E8),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: _isDark ? const Color(0xFF304820) : const Color(0xFFC8DDB8),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AiPulseDot(isLoading: _isAiLoading),
            const SizedBox(width: 8),
            Text(
              _isAiLoading ? 'Extracting insight...' : 'AI extract from source',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _isDark ? const Color(0xFF90C870) : const Color(0xFF4A7030),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Topics Grid ────────────────────────────────────────────────────────────

  Widget _buildTopicsGrid() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ..._topics.asMap().entries.map((e) => _buildTopicChip(e.key, e.value)),
        _buildAddTopicChip(),
      ],
    );
  }

  Widget _buildTopicChip(int index, TopicItem topic) {
    return GestureDetector(
      onTap: () => _selectTopic(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: topic.isSelected ? topic.selectedBg : topic.bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: topic.isSelected
                ? topic.selectedBg.withOpacity(0.8)
                : topic.borderColor,
            width: 1.5,
          ),
        ),
        child: Text(
          topic.label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: topic.isSelected ? topic.selectedText : topic.textColor,
          ),
        ),
      ),
    );
  }

  Widget _buildAddTopicChip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _isDark ? const Color(0xFF4A3A60) : const Color(0xFFC8B8A8),
          width: 1.5,
        ),
      ),
      child: Text(
        '+ Add',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: _isDark ? const Color(0xFF8A7AA0) : const Color(0xFF9A8878),
        ),
      ),
    );
  }

  // ── Source ─────────────────────────────────────────────────────────────────

  Widget _buildSourceBox() {
    final isFocused = _sourceFocus.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isFocused
              ? (_isDark ? const Color(0xFF5070C0) : const Color(0xFFB8D4E8))
              : _borderColor,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _sourceBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.link_rounded,
              size: 18,
              color: _sourceIcon,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _sourceController,
              focusNode: _sourceFocus,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Article title or URL... (optional)',
                hintStyle: TextStyle(
                  color: _textHint,
                  fontSize: 14,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Reminder Row ───────────────────────────────────────────────────────────

  Widget _buildReminderRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _reminderBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _reminderBorder, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Spaced reminders',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _reminderTitle,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Based on Ebbinghaus forgetting curve',
                  style: TextStyle(
                    fontSize: 12,
                    color: _reminderSub,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _spacedReminder = !_spacedReminder);
            },
            child: _buildToggle(_spacedReminder),
          ),
        ],
      ),
    );
  }

  Widget _buildToggle(bool isOn) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 44,
      height: 24,
      decoration: BoxDecoration(
        color: isOn
            ? (_isDark ? const Color(0xFFB07820) : const Color(0xFFE8A840))
            : (_isDark ? const Color(0xFF4A3820) : const Color(0xFFF5C87A)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 200),
        alignment: isOn ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 20,
          height: 20,
          margin: const EdgeInsets.all(2),
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  // ── Intervals Row ──────────────────────────────────────────────────────────

  Widget _buildIntervalsRow() {
    return Row(
      children: _intervals.map((day) {
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: day != _intervals.last ? 6 : 0),
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: _intervalBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _intervalBorder),
            ),
            child: Text(
              'Day $day',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _intervalText,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Toast ──────────────────────────────────────────────────────────────────

  Widget _buildToast() {
    return Positioned(
      bottom: 32,
      left: 0,
      right: 0,
      child: SlideTransition(
        position: _toastAnimation,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF2A5018) : const Color(0xFF4A7030),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('🌱', style: TextStyle(fontSize: 16)),
                SizedBox(width: 8),
                Text(
                  'Insight planted! First review tomorrow',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── AI Pulse Dot Widget ───────────────────────────────────────────────────────

class _AiPulseDot extends StatefulWidget {
  final bool isLoading;
  const _AiPulseDot({required this.isLoading});

  @override
  State<_AiPulseDot> createState() => _AiPulseDotState();
}

class _AiPulseDotState extends State<_AiPulseDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat(reverse: true);
    _anim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) => Opacity(
        opacity: _anim.value,
        child: Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: Color(0xFF7AB050),
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}