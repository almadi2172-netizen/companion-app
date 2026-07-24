import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rive/rive.dart';

import '../../../core/utils/app_constants.dart';
import '../../ai_engine/services/model_manager.dart';
import '../controllers/background_theme_controller.dart';
import '../controllers/character_controller.dart';
import '../controllers/emotion_controller.dart';

/// Single-screen UI.  Everything lives in one Scaffold → Stack.
class CharacterScreen extends StatefulWidget {
  const CharacterScreen({super.key});

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends State<CharacterScreen>
    with TickerProviderStateMixin {
  // ── Rive state machine ───────────────────────────────────────────────────
  StateMachineController? _riveController;
  SMIBool? _isHappy;
  SMIBool? _isExcited;
  SMIBool? _isSad;
  SMIBool? _isThinking;
  SMIBool? _isListening;
  bool _riveLoaded = false;

  // ── Fallback avatar animation ────────────────────────────────────────────
  late final AnimationController _idlePulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat(reverse: true);

  late final AnimationController _blinkCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );

  // ── Parallax background ──────────────────────────────────────────────────
  late final AnimationController _bgParallax = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  )..repeat();

  late final AnimationController _bgBreath = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat(reverse: true);

  // ── Input ────────────────────────────────────────────────────────────────
  final TextEditingController _textCtrl = TextEditingController();
  final FocusNode _textFocus = FocusNode();

  // ── Blink timer ──────────────────────────────────────────────────────────
  late final AnimationController _blinkScheduler = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..addStatusListener((_) => _scheduleBlink());

  @override
  void initState() {
    super.initState();
    _scheduleBlink();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initController());
  }

  void _scheduleBlink() {
    final delay = 3000 + Random().nextInt(3000);
    Future.delayed(Duration(milliseconds: delay), () {
      if (!mounted) return;
      _blinkCtrl.forward().then((_) => _blinkCtrl.reverse());
      _scheduleBlink();
    });
  }

  Future<void> _initController() async {
    final modelManager = context.read<ModelManager>();
    final controller = context.read<CharacterController>();
    try {
      final file = await modelManager.ensureModelReady(
        onProgress: (_) => setState(() {}),
      );
      await controller.init(file);
    } catch (_) {
      // Controller already sets its own error state.
    }
  }

  void _onRiveInit(Artboard artboard) {
    try {
      final ctrl = StateMachineController.fromArtboard(
        artboard,
        'CharacterStateMachine',
      );
      if (ctrl != null) {
        artboard.addController(ctrl);
        _riveController = ctrl;
        _isHappy = ctrl.findInput<bool>('isHappy') as SMIBool?;
        _isExcited = ctrl.findInput<bool>('isExcited') as SMIBool?;
        _isSad = ctrl.findInput<bool>('isSad') as SMIBool?;
        _isThinking = ctrl.findInput<bool>('isThinking') as SMIBool?;
        _isListening = ctrl.findInput<bool>('isListening') as SMIBool?;
        setState(() => _riveLoaded = true);
      }
    } catch (_) {
      // Rive file not present or state machine missing — use fallback avatar.
    }
  }

  void _applyEmotion(Emotion emotion) {
    if (!_riveLoaded) return;
    _isHappy?.value = emotion == Emotion.happy;
    _isExcited?.value = emotion == Emotion.excited;
    _isSad?.value = emotion == Emotion.sad;
    _isThinking?.value = emotion == Emotion.thinking;
    _isListening?.value = emotion == Emotion.listening;
  }

  @override
  void dispose() {
    _idlePulse.dispose();
    _blinkCtrl.dispose();
    _bgParallax.dispose();
    _bgBreath.dispose();
    _blinkScheduler.dispose();
    _textCtrl.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer3<CharacterController, BackgroundThemeController,
        ModelManager>(
      builder: (context, charCtrl, bgCtrl, modelManager, _) {
        _applyEmotion(charCtrl.emotion);

        return Scaffold(
          resizeToAvoidBottomInset: true,
          body: Stack(
            children: [
              // ── Layer 1: animated pixel-art background ───────────────────
              _PixelBackground(
                parallaxAnim: _bgParallax,
                breathAnim: _bgBreath,
                skyTop: bgCtrl.skyTop,
                skyBottom: bgCtrl.skyBottom,
                isNight: bgCtrl.isNight,
              ),

              // ── Layer 2 + 3 + 4: character, thought bubble, response ─────
              SafeArea(
                child: Column(
                  children: [
                    // Thought bubble (top)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, -0.3),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: charCtrl.thoughtText.isNotEmpty
                          ? _ThoughtBubble(
                              key: ValueKey(charCtrl.thoughtText),
                              text: charCtrl.thoughtText,
                            )
                          : const SizedBox(key: ValueKey('empty_thought')),
                    ),

                    // Character area
                    Expanded(
                      child: Center(
                        child: _CharacterWidget(
                          riveLoaded: _riveLoaded,
                          idlePulse: _idlePulse,
                          blinkAnim: _blinkCtrl,
                          emotion: charCtrl.emotion,
                          onRiveInit: _onRiveInit,
                        ),
                      ),
                    ),

                    // Response bubble (below character)
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 400),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.3),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      child: charCtrl.responseText.isNotEmpty
                          ? _ResponseBubble(
                              key: ValueKey(charCtrl.responseText),
                              text: charCtrl.responseText,
                            )
                          : const SizedBox(key: ValueKey('empty_response')),
                    ),

                    // ── Layer 5: control bar / download progress ───────────
                    _ControlBar(
                      modelManager: modelManager,
                      charCtrl: charCtrl,
                      textCtrl: _textCtrl,
                      textFocus: _textFocus,
                    ),

                    const SizedBox(height: 8),
                  ],
                ),
              ),

              // Error overlay
              if (charCtrl.state == ConversationState.error)
                _ErrorOverlay(
                  message: charCtrl.errorMessage ?? 'Bilinmeyen hata.',
                  onDismiss: charCtrl.clearError,
                ),
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Animated pixel-art background
// ─────────────────────────────────────────────────────────────────────────────

class _PixelBackground extends StatelessWidget {
  const _PixelBackground({
    required this.parallaxAnim,
    required this.breathAnim,
    required this.skyTop,
    required this.skyBottom,
    required this.isNight,
  });

  final Animation<double> parallaxAnim;
  final Animation<double> breathAnim;
  final Color skyTop;
  final Color skyBottom;
  final bool isNight;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([parallaxAnim, breathAnim]),
      builder: (context, _) {
        final opacity = 0.90 + 0.10 * breathAnim.value;
        return Opacity(
          opacity: opacity,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [skyTop, skyBottom],
              ),
            ),
            child: CustomPaint(
              painter: _PixelScenePainter(
                progress: parallaxAnim.value,
                isNight: isNight,
              ),
              size: Size.infinite,
            ),
          ),
        );
      },
    );
  }
}

class _PixelScenePainter extends CustomPainter {
  _PixelScenePainter({required this.progress, required this.isNight});

  final double progress;
  final bool isNight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    if (isNight) {
      // Pixel stars — far layer (slowest)
      paint.color = Colors.white.withOpacity(0.7);
      const farStars = [
        Offset(0.05, 0.05), Offset(0.20, 0.12), Offset(0.45, 0.08),
        Offset(0.65, 0.15), Offset(0.80, 0.04), Offset(0.90, 0.10),
        Offset(0.30, 0.20), Offset(0.55, 0.18), Offset(0.10, 0.25),
        Offset(0.72, 0.22),
      ];
      final farOffset = progress * 0.03;
      for (final s in farStars) {
        final x = ((s.dx + farOffset) % 1.0) * size.width;
        final y = s.dy * size.height;
        canvas.drawRect(Rect.fromLTWH(x, y, 2, 2), paint);
      }

      // Near layer (slightly faster)
      paint.color = Colors.white.withOpacity(0.5);
      const nearStars = [
        Offset(0.15, 0.30), Offset(0.38, 0.35), Offset(0.60, 0.28),
        Offset(0.85, 0.32), Offset(0.02, 0.40), Offset(0.50, 0.38),
      ];
      final nearOffset = progress * 0.06;
      for (final s in nearStars) {
        final x = ((s.dx + nearOffset) % 1.0) * size.width;
        final y = s.dy * size.height;
        canvas.drawRect(Rect.fromLTWH(x, y, 3, 3), paint);
      }
    } else {
      // Daytime pixel clouds — far layer
      paint.color = Colors.white.withOpacity(0.6);
      const farClouds = [Offset(0.1, 0.15), Offset(0.5, 0.10), Offset(0.85, 0.18)];
      final farOffset = progress * 0.04;
      for (final c in farClouds) {
        final x = ((c.dx + farOffset) % 1.1) * size.width;
        final y = c.dy * size.height;
        _drawPixelCloud(canvas, paint, x, y, 18);
      }

      // Near layer
      paint.color = Colors.white.withOpacity(0.8);
      const nearClouds = [Offset(0.3, 0.25), Offset(0.7, 0.22)];
      final nearOffset = progress * 0.08;
      for (final c in nearClouds) {
        final x = ((c.dx + nearOffset) % 1.1) * size.width;
        final y = c.dy * size.height;
        _drawPixelCloud(canvas, paint, x, y, 24);
      }
    }

    // Ground strip
    paint.color =
        isNight ? const Color(0xFF1E3A2F) : const Color(0xFF4CAF50);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.82, size.width, size.height * 0.18),
      paint,
    );
  }

  void _drawPixelCloud(Canvas canvas, Paint p, double x, double y, double size) {
    final s = size;
    // Simple pixel-art cloud shape: 3×2 grid of squares
    final positions = [
      Rect.fromLTWH(x, y + s, s * 3, s),
      Rect.fromLTWH(x + s, y, s, s),
      Rect.fromLTWH(x + s * 2, y, s, s),
    ];
    for (final r in positions) {
      canvas.drawRect(r, p);
    }
  }

  @override
  bool shouldRepaint(_PixelScenePainter old) =>
      old.progress != progress || old.isNight != isNight;
}

// ─────────────────────────────────────────────────────────────────────────────
// Character widget
// ─────────────────────────────────────────────────────────────────────────────

class _CharacterWidget extends StatelessWidget {
  const _CharacterWidget({
    required this.riveLoaded,
    required this.idlePulse,
    required this.blinkAnim,
    required this.emotion,
    required this.onRiveInit,
  });

  final bool riveLoaded;
  final Animation<double> idlePulse;
  final Animation<double> blinkAnim;
  final Emotion emotion;
  final void Function(Artboard) onRiveInit;

  @override
  Widget build(BuildContext context) {
    // Always render RiveAnimation.asset so it can attempt loading.
    // onRiveInit sets _riveLoaded = true when the state machine is found.
    // Until then (or if the .riv file is absent) the fallback avatar is shown.
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Rive layer — visible once loaded.
          Opacity(
            opacity: riveLoaded ? 1.0 : 0.0,
            child: RiveAnimation.asset(
              'assets/character.riv',
              fit: BoxFit.contain,
              onInit: onRiveInit,
            ),
          ),
          // Fallback avatar — shown while Rive is loading or unavailable.
          if (!riveLoaded)
            _FallbackAvatar(
              idlePulse: idlePulse,
              blinkAnim: blinkAnim,
              emotion: emotion,
            ),
        ],
      ),
    );
  }
}

class _FallbackAvatar extends StatelessWidget {
  const _FallbackAvatar({
    required this.idlePulse,
    required this.blinkAnim,
    required this.emotion,
  });

  final Animation<double> idlePulse;
  final Animation<double> blinkAnim;
  final Emotion emotion;

  Color get _bodyColor {
    switch (emotion) {
      case Emotion.happy:
        return const Color(0xFFFFD700);
      case Emotion.excited:
        return const Color(0xFFFF6B35);
      case Emotion.sad:
        return const Color(0xFF6B9FC2);
      case Emotion.thinking:
        return const Color(0xFF9B7FD4);
      case Emotion.listening:
        return const Color(0xFF4CAF50);
      case Emotion.neutral:
        return const Color(0xFF8BC4FF);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([idlePulse, blinkAnim]),
      builder: (context, _) {
        final scale = 0.97 + 0.05 * idlePulse.value;
        final eyeHeight = 1.0 - blinkAnim.value * 0.8;

        return Transform.scale(
          scale: scale,
          child: CustomPaint(
            size: const Size(180, 200),
            painter: _AvatarPainter(
              bodyColor: _bodyColor,
              eyeHeight: eyeHeight,
              emotion: emotion,
            ),
          ),
        );
      },
    );
  }
}

class _AvatarPainter extends CustomPainter {
  _AvatarPainter({
    required this.bodyColor,
    required this.eyeHeight,
    required this.emotion,
  });

  final Color bodyColor;
  final double eyeHeight;
  final Emotion emotion;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    final cx = size.width / 2;
    final cy = size.height * 0.45;
    final r = size.width * 0.38;

    // Body
    paint.color = bodyColor;
    canvas.drawCircle(Offset(cx, cy), r, paint);

    // Outline
    paint.color = Colors.black.withOpacity(0.3);
    paint.style = PaintingStyle.stroke;
    paint.strokeWidth = 3;
    canvas.drawCircle(Offset(cx, cy), r, paint);
    paint.style = PaintingStyle.fill;

    // Eyes
    paint.color = Colors.white;
    final eyeR = r * 0.18;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - r * 0.3, cy - r * 0.1),
        width: eyeR * 2,
        height: eyeR * 2 * eyeHeight,
      ),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + r * 0.3, cy - r * 0.1),
        width: eyeR * 2,
        height: eyeR * 2 * eyeHeight,
      ),
      paint,
    );

    // Pupils
    paint.color = Colors.black87;
    final pupilR = eyeR * 0.55;
    canvas.drawCircle(Offset(cx - r * 0.3, cy - r * 0.1), pupilR, paint);
    canvas.drawCircle(Offset(cx + r * 0.3, cy - r * 0.1), pupilR, paint);

    // Mouth based on emotion
    final mouthPaint = Paint()
      ..color = Colors.black87
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final mouthY = cy + r * 0.35;
    final mouthPath = Path();
    switch (emotion) {
      case Emotion.happy:
      case Emotion.excited:
        mouthPath.moveTo(cx - r * 0.25, mouthY);
        mouthPath.quadraticBezierTo(cx, mouthY + r * 0.18, cx + r * 0.25, mouthY);
        break;
      case Emotion.sad:
        mouthPath.moveTo(cx - r * 0.25, mouthY + r * 0.08);
        mouthPath.quadraticBezierTo(cx, mouthY - r * 0.10, cx + r * 0.25, mouthY + r * 0.08);
        break;
      default:
        mouthPath.moveTo(cx - r * 0.2, mouthY);
        mouthPath.lineTo(cx + r * 0.2, mouthY);
    }
    canvas.drawPath(mouthPath, mouthPaint);
  }

  @override
  bool shouldRepaint(_AvatarPainter old) =>
      old.bodyColor != bodyColor ||
      old.eyeHeight != eyeHeight ||
      old.emotion != emotion;
}

// ─────────────────────────────────────────────────────────────────────────────
// Thought bubble
// ─────────────────────────────────────────────────────────────────────────────

class _ThoughtBubble extends StatelessWidget {
  const _ThoughtBubble({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.55),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white60),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontStyle: FontStyle.italic,
            fontSize: 13,
            color: Color(0xFF444444),
          ),
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Response bubble
// ─────────────────────────────────────────────────────────────────────────────

class _ResponseBubble extends StatelessWidget {
  const _ResponseBubble({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF2196F3).withOpacity(0.88),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.18),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            color: Colors.white,
            height: 1.5,
          ),
          textAlign: TextAlign.center,
          maxLines: 5,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Control bar
// ─────────────────────────────────────────────────────────────────────────────

class _ControlBar extends StatelessWidget {
  const _ControlBar({
    required this.modelManager,
    required this.charCtrl,
    required this.textCtrl,
    required this.textFocus,
  });

  final ModelManager modelManager;
  final CharacterController charCtrl;
  final TextEditingController textCtrl;
  final FocusNode textFocus;

  @override
  Widget build(BuildContext context) {
    // Show download UI if the model isn't ready yet.
    if (modelManager.status == ModelStatus.downloading ||
        modelManager.status == ModelStatus.notDownloaded ||
        modelManager.status == ModelStatus.verifying) {
      return _DownloadProgress(manager: modelManager);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          if (charCtrl.sttAvailable) ...[
            _MicButton(charCtrl: charCtrl),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.85),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white60),
              ),
              child: TextField(
                controller: textCtrl,
                focusNode: textFocus,
                style: const TextStyle(fontSize: 15),
                decoration: const InputDecoration(
                  hintText: 'Bir şey yaz...',
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onSubmitted: (v) {
                  charCtrl.sendText(v);
                  textCtrl.clear();
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          _SendButton(
            onTap: () {
              charCtrl.sendText(textCtrl.text);
              textCtrl.clear();
              textFocus.unfocus();
            },
          ),
        ],
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({required this.charCtrl});
  final CharacterController charCtrl;

  @override
  Widget build(BuildContext context) {
    final isListening = charCtrl.isListening;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: isListening ? 58 : 50,
      height: isListening ? 58 : 50,
      child: FloatingActionButton(
        heroTag: 'mic',
        onPressed: isListening ? charCtrl.stopListening : charCtrl.startListening,
        backgroundColor:
            isListening ? Colors.red : const Color(0xFF2196F3),
        elevation: isListening ? 8 : 4,
        child: Icon(
          isListening ? Icons.mic : Icons.mic_none,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'send',
      mini: true,
      onPressed: onTap,
      backgroundColor: const Color(0xFF4CAF50),
      child: const Icon(Icons.send, color: Colors.white, size: 20),
    );
  }
}

class _DownloadProgress extends StatelessWidget {
  const _DownloadProgress({required this.manager});
  final ModelManager manager;

  @override
  Widget build(BuildContext context) {
    final percent = (manager.progress * 100).toStringAsFixed(0);
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Yerel model indiriliyor (~1 GB)',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.white,
              shadows: [Shadow(blurRadius: 4, color: Colors.black45)],
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: manager.progress > 0 ? manager.progress : null,
              minHeight: 10,
              backgroundColor: Colors.white30,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFF2196F3)),
            ),
          ),
          if (manager.progress > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '$percent%',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          if (manager.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                manager.errorMessage!,
                style:
                    const TextStyle(color: Colors.redAccent, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Error overlay
// ─────────────────────────────────────────────────────────────────────────────

class _ErrorOverlay extends StatelessWidget {
  const _ErrorOverlay({required this.message, required this.onDismiss});
  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onDismiss,
      child: Container(
        color: Colors.black54,
        alignment: Alignment.center,
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.warning_amber_rounded,
                      color: Colors.orange, size: 36),
                  const SizedBox(height: 12),
                  Text(
                    message,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: onDismiss,
                    child: const Text('Tamam'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
