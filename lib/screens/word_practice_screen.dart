import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../audio/word_tts.dart';
import '../words/word_bank.dart';

/// Type / tap letters to spell. Speaking the English word starts on the
/// **first letter** of the current target (cross-platform via [WordTts]).
class WordPracticeScreen extends StatefulWidget {
  const WordPracticeScreen({super.key});

  @override
  State<WordPracticeScreen> createState() => _WordPracticeScreenState();
}

class _WordPracticeScreenState extends State<WordPracticeScreen> {
  final FocusNode _focus = FocusNode();
  final List<VocabWord> _deck = List<VocabWord>.from(kStarterWords)..shuffle();
  int _index = 0;
  String _typed = '';
  bool _spokeThisWord = false;
  int _correct = 0;

  VocabWord get _word => _deck[_index % _deck.length];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await WordTts.unlock();
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    WordTts.stop();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _onLetter(String raw) async {
    final ch = raw.toLowerCase();
    if (ch.length != 1 || !RegExp(r'[a-z]').hasMatch(ch)) return;

    final target = _word.en.toLowerCase();

    // First letter of this card → speak English word immediately.
    if (!_spokeThisWord && ch == target[0]) {
      _spokeThisWord = true;
      await WordTts.speak(_word.en);
    }

    if (_typed.length >= target.length) return;

    final next = _typed + ch;
    setState(() => _typed = next);

    if (next == target) {
      _correct++;
      await Future<void>.delayed(const Duration(milliseconds: 280));
      if (!mounted) return;
      _nextWord();
    } else if (!target.startsWith(next)) {
      // Wrong streak — reset typed, keep spoke flag so we don't re-spam TTS
      // unless they clear and hit first letter again after reset.
      setState(() {
        _typed = '';
        _spokeThisWord = false;
      });
    }
  }

  void _nextWord() {
    setState(() {
      _index++;
      if (_index % _deck.length == 0) {
        _deck.shuffle();
      }
      _typed = '';
      _spokeThisWord = false;
    });
    _focus.requestFocus();
  }

  void _replay() => WordTts.speak(_word.en);

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final label = event.character;
    if (label != null && label.isNotEmpty) {
      _onLetter(label);
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.backspace) {
      setState(() {
        if (_typed.isNotEmpty) {
          _typed = _typed.substring(0, _typed.length - 1);
        }
        if (_typed.isEmpty) _spokeThisWord = false;
      });
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.enter) {
      _replay();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final target = _word.en;
    final masked = List.generate(target.length, (i) {
      if (i < _typed.length) return _typed[i];
      return '_';
    }).join(' ');

    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('练单词'),
          actions: [
            TextButton(
              onPressed: _replay,
              child: const Text('再听一次'),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              children: [
                Text(
                  '打出英文首字母就会朗读 · 已对 $_correct',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  _word.zh,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    color: cs.primary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '首字母 ${target[0].toUpperCase()}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  masked,
                  style: const TextStyle(
                    fontSize: 28,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _spokeThisWord ? '正在拼：${_word.en}' : '先点首字母听发音',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                ),
                const Spacer(),
                _LetterPad(onLetter: _onLetter),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _typed = '';
                            _spokeThisWord = false;
                          });
                        },
                        child: const Text('清空'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: _nextWord,
                        child: const Text('跳过'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LetterPad extends StatelessWidget {
  const _LetterPad({required this.onLetter});

  final ValueChanged<String> onLetter;

  static const _rows = [
    'qwertyuiop',
    'asdfghjkl',
    'zxcvbnm',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final row in _rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (final ch in row.split(''))
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Material(
                        color: const Color(0xFF152033),
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => onLetter(ch),
                          child: SizedBox(
                            height: 42,
                            child: Center(
                              child: Text(
                                ch.toUpperCase(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
