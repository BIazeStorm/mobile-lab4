import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'dictionary.dart';

void main() {
  runApp(const WordleApp());
}

class WordleApp extends StatelessWidget {
  const WordleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Слівце',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF10B981),
          brightness: Brightness.dark,
        ),
      ),
      home: const GameScreen(),
    );
  }
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  static const List<List<String>> keyboardRows = [
    ['Й', 'Ц', 'У', 'К', 'Е', 'Н', 'Г', 'Ш', 'Щ', 'З', 'Х', 'Ї'],
    ['Ф', 'І', 'В', 'А', 'П', 'Р', 'О', 'Л', 'Д', 'Ж', 'Є'],
    ['ENTER', 'Я', 'Ч', 'С', 'М', 'И', 'Т', 'Ь', 'Б', 'Ю', 'DEL'],
  ];

  String targetWord = '';
  List<String> guesses = List.filled(6, '');
  int currentTry = 0;
  String currentGuess = '';
  bool isGameOver = false;
  bool isLoading = true;
  bool isAnimating = false;

  String toastMessage = '';
  bool showToast = false;
  Timer? _toastTimer;
  Timer? _flipTimer;

  late AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
    startNewGame();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _flipTimer?.cancel();
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> startNewGame() async {
    _toastTimer?.cancel();
    _flipTimer?.cancel();
    setState(() {
      isLoading = true;
      showToast = false;
    });

    await Future.delayed(const Duration(milliseconds: 250));
    final random = Random();
    setState(() {
      targetWord = kUkrainianWords[random.nextInt(kUkrainianWords.length)].toUpperCase();
      guesses = List.filled(6, '');
      currentTry = 0;
      currentGuess = '';
      isGameOver = false;
      isAnimating = false;
      isLoading = false;
    });
  }

  void triggerError(String msg) {
    HapticFeedback.heavyImpact();
    _shakeController.forward(from: 0.0);
    _toastTimer?.cancel();

    setState(() {
      toastMessage = msg;
      showToast = true;
    });

    _toastTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          showToast = false;
        });
      }
    });
  }

  List<String> getEvaluatedRow(String guess, String target) {
    final List<String> result = List<String>.filled(5, 'absent');
    if (guess.length != 5 || target.length != 5) return result;

    final List<String?> targetChars = List<String?>.from(target.toUpperCase().split(''));
    final List<String?> guessChars = List<String?>.from(guess.toUpperCase().split(''));

    // 1. Точні збіги на своїх місцях
    for (int i = 0; i < 5; i++) {
      if (guessChars[i] == targetChars[i]) {
        result[i] = 'correct';
        targetChars[i] = null;
        guessChars[i] = null;
      }
    }

    // 2. Літери, які є в слові на інших позиціях
    for (int i = 0; i < 5; i++) {
      final String? ch = guessChars[i];
      if (ch != null) {
        final int index = targetChars.indexOf(ch);
        if (index != -1) {
          result[i] = 'present';
          targetChars[index] = null;
        }
      }
    }

    return result;
  }

  void handleKeyPress(String key) {
    if (isGameOver || isAnimating) return;

    HapticFeedback.selectionClick();

    if (key == 'ENTER') {
      if (currentGuess.length != 5) {
        triggerError("Слово має містити 5 літер");
        return;
      }
      if (!kUkrainianWords.contains(currentGuess)) {
        triggerError("Такого слова немає у словнику!");
        return;
      }
      if (guesses.sublist(0, currentTry).contains(currentGuess)) {
        triggerError("Ви вже вводили це слово!");
        return;
      }

      final submittedWord = currentGuess;
      final rowIndex = currentTry;

      setState(() {
        isAnimating = true;
        guesses[rowIndex] = submittedWord;
      });

      _flipTimer = Timer(const Duration(milliseconds: 1500), () {
        if (!mounted) return;
        setState(() {
          isAnimating = false;
        });

        if (submittedWord == targetWord) {
          setState(() {
            isGameOver = true;
          });
          showEndGameModal("Перемога! 🎉", "Ви відгадали слово!\n\n$targetWord");
        } else if (rowIndex == 5) {
          setState(() {
            isGameOver = true;
          });
          showEndGameModal("Гру завершено", "Загадане слово:\n\n$targetWord");
        } else {
          setState(() {
            currentTry = rowIndex + 1;
            currentGuess = '';
          });
        }
      });
    } else if (key == 'DEL') {
      if (currentGuess.isNotEmpty) {
        setState(() {
          currentGuess = currentGuess.substring(0, currentGuess.length - 1);
        });
      }
    } else {
      if (currentGuess.length < 5) {
        setState(() {
          currentGuess += key;
        });
      }
    }
  }

  Color getKeyColor(String key) {
    if (key == 'ENTER' || key == 'DEL') return const Color(0xFF475569);

    int priority = 0;
    int limit = isGameOver ? currentTry + 1 : currentTry;

    for (int i = 0; i < limit; i++) {
      String word = guesses[i];
      if (word.length != 5) continue;
      List<String> statuses = getEvaluatedRow(word, targetWord);
      for (int j = 0; j < 5; j++) {
        if (word[j] == key) {
          String st = statuses[j];
          if (st == 'correct' && priority < 3) {
            priority = 3;
          } else if (st == 'present' && priority < 2) {
            priority = 2;
          } else if (st == 'absent' && priority < 1) {
            priority = 1;
          }
        }
      }
    }

    if (priority == 3) return const Color(0xFF10B981);
    if (priority == 2) return const Color(0xFFF59E0B);
    if (priority == 1) return const Color(0xFF1E293B);
    return const Color(0xFF334155);
  }

  void showEndGameModal(String title, String message) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: Color(0xFFF8FAFC), fontWeight: FontWeight.bold, fontSize: 22),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Color(0xFF94A3B8)),
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        ),
        content: Text(
          message,
          style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 18, height: 1.4),
          textAlign: TextAlign.center,
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                startNewGame();
              },
              child: const Text(
                "Нова гра",
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Color(0xFF10B981))),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          style: IconButton.styleFrom(backgroundColor: const Color(0xFF334155)),
                          icon: const Icon(Icons.refresh, color: Colors.white),
                          onPressed: startNewGame,
                        ),
                        const Text(
                          "СЛІВЦЕ",
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFF8FAFC),
                            letterSpacing: 2,
                          ),
                        ),
                        IconButton(
                          style: IconButton.styleFrom(backgroundColor: const Color(0xFF334155)),
                          icon: const Text(
                            "?",
                            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                          ),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                backgroundColor: const Color(0xFF1E293B),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                title: const Text("Правила гри", style: TextStyle(color: Colors.white)),
                                content: const Text(
                                  "Вгадайте слово з 5 літер за 6 спроб.\n\n"
                                  "Зелений — літера на своєму місці.\n"
                                  "Жовтий — літера є в слові, але на іншому місці.\n"
                                  "Сірий — літери немає в слові.",
                                  style: TextStyle(color: Color(0xFFCBD5E1), height: 1.4),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(dialogContext).pop(),
                                    child: const Text("ОК", style: TextStyle(color: Color(0xFF10B981))),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _shakeController,
                    builder: (context, child) {
                      double dx = sin(_shakeController.value * pi * 4) * 10;
                      return Transform.translate(
                        offset: Offset(dx, 0),
                        child: Column(
                          children: List.generate(6, (rowIndex) {
                            bool isCurrentRow = rowIndex == currentTry;
                            String rawWord = isCurrentRow ? currentGuess : guesses[rowIndex];
                            String rowWord = rawWord.padRight(5, ' ');
                            bool animateThisRow = isCurrentRow && isAnimating;
                            bool isFinishedRow = (!isCurrentRow && guesses[rowIndex].length == 5) ||
                                (isGameOver && guesses[rowIndex].length == 5);

                            List<String> evaluatedStatuses = (isFinishedRow || animateThisRow)
                                ? getEvaluatedRow(rawWord.padRight(5, ' '), targetWord)
                                : List.filled(5, 'idle');

                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(5, (colIndex) {
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 4),
                                    child: FlipCardCell(
                                      char: rowWord[colIndex],
                                      status: evaluatedStatuses[colIndex],
                                      isAnimating: animateThisRow,
                                      delay: colIndex * 300,
                                    ),
                                  );
                                }),
                              ),
                            );
                          }),
                        ),
                      );
                    },
                  ),
                  Column(
                    children: keyboardRows.map((row) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: row.map((key) {
                            bool isSpecial = key == 'ENTER' || key == 'DEL';
                            return Expanded(
                              flex: isSpecial ? 3 : 2,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: getKeyColor(key),
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 46),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                  onPressed: () => handleKeyPress(key),
                                  child: Text(
                                    key,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: isSpecial ? 11 : 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 72,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !showToast,
                child: AnimatedOpacity(
                  opacity: showToast ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 250),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF334155),
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4)),
                        ],
                      ),
                      child: Text(
                        toastMessage,
                        style: const TextStyle(color: Color(0xFFF8FAFC), fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FlipCardCell extends StatefulWidget {
  final String char;
  final String status;
  final bool isAnimating;
  final int delay;

  const FlipCardCell({
    super.key,
    required this.char,
    required this.status,
    required this.isAnimating,
    required this.delay,
  });

  @override
  State<FlipCardCell> createState() => _FlipCardCellState();
}

class _FlipCardCellState extends State<FlipCardCell> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleY;
  Timer? _startDelayTimer;

  Color bgColor = Colors.transparent;
  Color borderColor = const Color(0xFF334155);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _scaleY = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeIn)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOut)),
        weight: 50,
      ),
    ]).animate(_controller);

    _applyInstantColors();
  }

  void _applyInstantColors() {
    if (widget.status == 'correct') {
      bgColor = const Color(0xFF10B981);
      borderColor = const Color(0xFF10B981);
    } else if (widget.status == 'present') {
      bgColor = const Color(0xFFF59E0B);
      borderColor = const Color(0xFFF59E0B);
    } else if (widget.status == 'absent') {
      bgColor = const Color(0xFF475569);
      borderColor = const Color(0xFF475569);
    } else {
      bgColor = Colors.transparent;
      borderColor = const Color(0xFF334155);
    }
  }

  @override
  void didUpdateWidget(covariant FlipCardCell oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.isAnimating && !oldWidget.isAnimating && widget.status != 'idle') {
      _startDelayTimer?.cancel();
      _controller.reset();
      _applyInstantColors();

      _startDelayTimer = Timer(Duration(milliseconds: widget.delay), () {
        if (!mounted) return;
        Timer(const Duration(milliseconds: 150), () {
          if (mounted) {
            setState(() {
              _applyInstantColors();
            });
          }
        });
        _controller.forward();
      });
    } else if (!widget.isAnimating) {
      _startDelayTimer?.cancel();
      if (_controller.value != 0.0 && _controller.value != 1.0) {
        _controller.value = 1.0;
      }
      setState(() {
        _applyInstantColors();
      });
    }
  }

  @override
  void dispose() {
    _startDelayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Color currentBg = bgColor;
    Color currentBorder = borderColor;

    if (widget.isAnimating && widget.status != 'idle') {
      if (_controller.value < 0.5) {
        currentBg = Colors.transparent;
        currentBorder = const Color(0xFF334155);
      } else {
        if (widget.status == 'correct') {
          currentBg = const Color(0xFF10B981);
          currentBorder = const Color(0xFF10B981);
        } else if (widget.status == 'present') {
          currentBg = const Color(0xFFF59E0B);
          currentBorder = const Color(0xFFF59E0B);
        } else {
          currentBg = const Color(0xFF475569);
          currentBorder = const Color(0xFF475569);
        }
      }
    }

    return AnimatedBuilder(
      animation: _scaleY,
      builder: (context, child) {
        final y = _scaleY.value.clamp(0.01, 1.0);
        return Transform(
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..scaleByDouble(1.0, y, 1.0, 1.0),
          alignment: Alignment.center,
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: currentBg,
              border: Border.all(color: currentBorder, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Text(
              widget.char.trim(),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        );
      },
    );
  }
}