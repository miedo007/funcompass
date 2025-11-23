import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

final InAppReview _inAppReview = InAppReview.instance;

// Widget platform channel
const _widgetChannel = MethodChannel('com.thescript.funcompass/widget');
final GlobalKey<NavigatorState> _appNavigatorKey = GlobalKey<NavigatorState>();
final _SubscriptionDeepLinkCoordinator _subscriptionDeepLinkCoordinator =
    _SubscriptionDeepLinkCoordinator();

Future<void> updateWidget({
  required double heading,
  required String direction,
  required CompassSkin skin,
  required Color ringColor,
  required bool isPremium,
}) async {
  try {
    final bgColor = skin.backgroundColor;
    final letterColor = skin.letterColor;

    await _widgetChannel.invokeMethod('updateWidget', {
      'heading': heading,
      'direction': direction,
      'skinId': skin.id,
      'bgRed': bgColor.r,
      'bgGreen': bgColor.g,
      'bgBlue': bgColor.b,
      'letterRed': letterColor.r,
      'letterGreen': letterColor.g,
      'letterBlue': letterColor.b,
      'ringRed': ringColor.r,
      'ringGreen': ringColor.g,
      'ringBlue': ringColor.b,
      'isPremium': isPremium,
    });
  } catch (e) {
    // Widget update failed, ignore on non-iOS platforms
    debugPrint('Widget update failed: $e');
  }
}

class _SubscriptionDeepLinkCoordinator {
  bool _pendingPresentation = false;
  bool _isPresenting = false;

  Future<void> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }

    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'subscriptionDeepLinkTriggered') {
        try {
          final consumed =
              await _widgetChannel.invokeMethod<bool>('consumeSubscriptionDeepLink') ??
                  false;
          if (consumed) {
            requestOpen();
          }
        } catch (_) {
          // Ignore if channel isn't available (e.g., tests)
        }
      }
    });

    try {
      final shouldOpen =
          await _widgetChannel.invokeMethod<bool>('consumeSubscriptionDeepLink') ??
              false;
      if (shouldOpen) {
        _pendingPresentation = true;
      }
    } catch (_) {
      // No widget support available (e.g., on Android)
    }
  }

  void requestOpen() {
    _pendingPresentation = true;
    _maybePresent();
  }

  void processPending() {
    _maybePresent();
  }

  void _maybePresent() {
    if (!_pendingPresentation || _isPresenting) return;

    final navigator = _appNavigatorKey.currentState;
    if (navigator == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybePresent());
      return;
    }

    _pendingPresentation = false;
    _isPresenting = true;
    navigator
        .push(
          MaterialPageRoute<void>(
            builder: (_) => const SubscriptionPage(),
          ),
        )
        .whenComplete(() {
          _isPresenting = false;
          if (_pendingPresentation) {
            _maybePresent();
          }
        });
  }
}

const _displayFontFamily = '.SF Pro Display';
const _textFontFamily = '.SF Pro Text';

const _termsUrl = 'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/';
const _privacyUrl = 'https://docs.google.com/document/d/1GGduvRVdPEk4ASX04e5As3OERoDEkq9NyKAhaqj2nJg/edit?tab=t.0#heading=h.7rikaxfdbgfd';
const _warmLetter = Color(0xFFE7DFD0);
const _warmGrey = Color(0xFFC9C4B6);
const _bgTop = Color(0xFF172234);
const _bgMid = Color(0xFF111A2A);
const _bgBottom = Color(0xFF0D1421);
const _ringTint = Color(0xFFB7C4D3);
const _revenueCatEntitlementId = '(fun) Compass +';
const _revenueCatApiKeyIOS = 'appl_fUvPOfOAlgLKmYDkjVtgHBXLoCs';
const _revenueCatApiKeyAndroid = '';

bool get _supportsInAppPurchases =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android);

String? _apiKeyForCurrentPlatform() {
  if (!_supportsInAppPurchases) return null;
  return defaultTargetPlatform == TargetPlatform.iOS
      ? _revenueCatApiKeyIOS
      : _revenueCatApiKeyAndroid;
}

Future<void> _configureRevenueCat() async {
  final apiKey = _apiKeyForCurrentPlatform();
  if (apiKey == null || apiKey.isEmpty) {
    debugPrint('RevenueCat API key is missing for ${defaultTargetPlatform.name}.');
    return;
  }

  await Purchases.setLogLevel(LogLevel.warn);
  await Purchases.configure(PurchasesConfiguration(apiKey));
}

TextStyle _displayTextStyle({
  double? fontSize,
  FontWeight fontWeight = FontWeight.w700,
  double? letterSpacing,
  Color? color,
  List<Shadow>? shadows,
}) {
  return TextStyle(
    fontFamily: _displayFontFamily,
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    color: color,
    shadows: shadows,
  );
}

TextStyle _bodyTextStyle({
  double? fontSize,
  FontWeight fontWeight = FontWeight.w600,
  double? letterSpacing,
  double? height,
  Color? color,
  List<Shadow>? shadows,
}) {
  return TextStyle(
    fontFamily: _textFontFamily,
    fontSize: fontSize,
    fontWeight: fontWeight,
    letterSpacing: letterSpacing,
    height: height,
    color: color,
    shadows: shadows,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _configureRevenueCat();
  await _subscriptionDeepLinkCoordinator.initialize();
  runApp(const CompassApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _subscriptionDeepLinkCoordinator.processPending();
  });
}

class CompassApp extends StatelessWidget {
  const CompassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CompassSettings(),
      child: MaterialApp(
        navigatorKey: _appNavigatorKey,
        title: '(fun) Compass',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: _textFontFamily,
          colorScheme: const ColorScheme.dark(
            primary: _warmLetter,
            surface: _bgBottom,
          ),
          textTheme: Typography().white.apply(
            fontFamily: _textFontFamily,
            bodyColor: Colors.white.withOpacity(0.9),
            displayColor: Colors.white.withOpacity(0.9),
          ),
        ),
        home: const SplashScreen(),
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _fallController;
  late AnimationController _bounceController;
  late AnimationController _textController;
  late AnimationController _missionController;
  late AnimationController _fadeOutController;

  late Animation<double> _fallAnimation;
  late Animation<double> _squashAnimation;
  late Animation<double> _bounceAnimation;
  late Animation<double> _slideAnimation;
  late Animation<double> _textFadeAnimation;
  late Animation<double> _textSlideAnimation;
  late Animation<double> _missionFadeAnimation;
  late Animation<double> _missionSlideAnimation;
  late Animation<double> _fadeOutAnimation;

  @override
  void initState() {
    super.initState();

    // Precache skin background images during splash to avoid lag later
    WidgetsBinding.instance.addPostFrameCallback((_) {
      precacheImage(const AssetImage('assets/backgrounds/Slate_BG.jpg'), context);
      precacheImage(const AssetImage('assets/backgrounds/Carbon.jpg'), context);
    });

    // Fall animation (0.1s -> 0.45s = 350ms)
    _fallController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    // Bounce animation (0.45s -> 0.55s = 100ms)
    _bounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    // Text fade animation (0.55s -> 0.9s = 350ms)
    _textController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );

    // Mission text animation (0.9s -> 1.3s = 400ms)
    _missionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    // Fade out animation before transition
    _fadeOutController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeOutAnimation = Tween<double>(begin: 1, end: 0).animate(
      CurvedAnimation(parent: _fadeOutController, curve: Curves.easeOut),
    );

    // Fall: starts fast, slows before impact
    _fallAnimation = Tween<double>(begin: -200, end: 3).animate(
      CurvedAnimation(parent: _fallController, curve: Curves.easeInQuad),
    );

    // Squash on impact
    _squashAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.85), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 1.0), weight: 70),
    ]).animate(_bounceController);

    // Bounce up and settle - more pronounced bounce
    _bounceAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -35.0), weight: 40),
      TweenSequenceItem(tween: Tween(begin: -35.0, end: 0.0), weight: 60),
    ]).animate(CurvedAnimation(parent: _bounceController, curve: Curves.easeOut));

    // Slide dot to right position
    _slideAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOutCubic),
    );

    // Text fade and slide
    _textFadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOut),
    );
    _textSlideAnimation = Tween<double>(begin: 6, end: 0).animate(
      CurvedAnimation(parent: _textController, curve: Curves.easeOut),
    );

    // Mission fade and slide
    _missionFadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _missionController, curve: Curves.easeOut),
    );
    _missionSlideAnimation = Tween<double>(begin: 10, end: 0).animate(
      CurvedAnimation(parent: _missionController, curve: Curves.easeOut),
    );

    _startAnimation();
  }

  Future<void> _startAnimation() async {
    // 0.1s delay before dot appears and falls
    await Future.delayed(const Duration(milliseconds: 100));

    // Dot falls
    await _fallController.forward();

    // Impact + bounce
    await _bounceController.forward();

    // Text appears + dot slides
    await _textController.forward();

    // Mission text appears
    await Future.delayed(const Duration(milliseconds: 50));
    await _missionController.forward();

    // Hold for a moment
    await Future.delayed(const Duration(milliseconds: 1800));

    // Fade out content before navigating
    await _fadeOutController.forward();

    if (mounted) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const CompassHomePage(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    }
  }

  @override
  void dispose() {
    _fallController.dispose();
    _bounceController.dispose();
    _textController.dispose();
    _missionController.dispose();
    _fadeOutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedBuilder(
        animation: _fadeOutController,
        builder: (context, child) {
          return Opacity(
            opacity: _fadeOutAnimation.value,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 50,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _fallController,
                        _bounceController,
                        _textController,
                      ]),
                      builder: (context, child) {
                        // Calculate dot horizontal position - lands closer to (fun)
                        final dotOffset = _slideAnimation.value * 50; // slide right

                        return Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            // (fun) text - fades in and slides up
                            Opacity(
                              opacity: _textFadeAnimation.value,
                              child: Transform.translate(
                                offset: Offset(-12, _textSlideAnimation.value),
                                child: Text(
                                  '(fun)',
                                  style: _bodyTextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            // Red dot - falls, bounces, then slides (smaller on splash)
                            Transform.translate(
                              offset: Offset(
                                dotOffset,
                                _fallAnimation.value + _bounceAnimation.value,
                              ),
                              child: Transform.scale(
                                scaleY: _squashAnimation.value,
                                scaleX: 2 - _squashAnimation.value, // inverse squash horizontally
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE53935),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.6),
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                  AnimatedBuilder(
                    animation: _missionController,
                    builder: (context, child) {
                      return Opacity(
                        opacity: _missionFadeAnimation.value,
                        child: Transform.translate(
                          offset: Offset(0, _missionSlideAnimation.value),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 48),
                            child: Text(
                              'we turn simple utilities\ninto tiny moments of delight.',
                              textAlign: TextAlign.center,
                              style: _bodyTextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class CompassHomePage extends StatefulWidget {
  const CompassHomePage({super.key});

  @override
  State<CompassHomePage> createState() => _CompassHomePageState();
}

class _CompassHomePageState extends State<CompassHomePage> with TickerProviderStateMixin {
  StreamSubscription<CompassEvent>? _headingSubscription;
  Timer? _fallbackTimer;
  double? _heading;
  double _simulatedHeading = 12;
  String _direction = 'N';
  String? _lastDirection;
  bool _hasFirstReading = false;

  late AnimationController _revealController;
  late Animation<double> _revealAnimation;

  // Falling dot animation (from title to banner)
  late AnimationController _dotFallController;
  late Animation<double> _dotFallYAnimation;
  late AnimationController _dotBounceController;
  late Animation<double> _dotBounceYAnimation;
  late Animation<double> _dotRollXAnimation;
  late Animation<double> _dotSquashAnimation;
  late Animation<double> _dotRotationAnimation;
  bool _dotHasFallen = false;

  @override
  void initState() {
    super.initState();

    // Setup reveal animation for compass readout
    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _revealAnimation = CurvedAnimation(
      parent: _revealController,
      curve: Curves.easeOut,
    );

    // Setup falling dot animations
    _setupDotAnimations();

    // Delay heading listener to let the page render first
    Future.delayed(const Duration(milliseconds: 200), () {
      if (mounted) _listenForHeading();
    });

    // Fallback: if calibration doesn't trigger reveal after 1.5s, reveal anyway
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (!_hasFirstReading && mounted) {
        _hasFirstReading = true;
        _revealController.forward();
      }
    });

    // Start dot fall after 5 seconds
    Future.delayed(const Duration(milliseconds: 5000), () {
      if (mounted) _startDotFall();
    });

    // Pre-warm the settings sheet by briefly opening/closing it invisibly
    // This pre-builds the widget tree so first tap is instant
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) _prewarmSettingsSheet();
    });
  }

  Future<void> _prewarmSettingsSheet() async {
    // Show the sheet with zero duration and immediately pop it
    // This builds the widget tree once, caching it for future opens
    final navigator = Navigator.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      barrierColor: Colors.transparent, // Invisible barrier
      builder: (_) => const Opacity(
        opacity: 0, // Invisible sheet
        child: CompassSettingsSheet(),
      ),
    ).then((_) {});
    // Pop immediately after showing
    await Future.delayed(const Duration(milliseconds: 50));
    if (mounted && navigator.canPop()) {
      navigator.pop();
    }
  }

  void _setupDotAnimations() {
    // Phase 1: Fall from title to banner (600ms)
    _dotFallController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _dotFallYAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _dotFallController, curve: Curves.easeInQuad),
    );

    // Phase 2: Bounce and roll to right (800ms)
    _dotBounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _dotBounceYAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -25.0)
          .chain(CurveTween(curve: Curves.easeOut)), weight: 25),
      TweenSequenceItem(tween: Tween(begin: -25.0, end: 0.0)
          .chain(CurveTween(curve: Curves.easeIn)), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -10.0)
          .chain(CurveTween(curve: Curves.easeOut)), weight: 15),
      TweenSequenceItem(tween: Tween(begin: -10.0, end: 0.0)
          .chain(CurveTween(curve: Curves.easeIn)), weight: 15),
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -3.0), weight: 10),
      TweenSequenceItem(tween: Tween(begin: -3.0, end: 0.0), weight: 15),
    ]).animate(_dotBounceController);

    _dotRollXAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _dotBounceController, curve: Curves.easeOutCubic),
    );

    _dotSquashAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.7), weight: 5),
      TweenSequenceItem(tween: Tween(begin: 0.7, end: 1.0), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.8), weight: 5),
      TweenSequenceItem(tween: Tween(begin: 0.8, end: 1.0), weight: 25),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.9), weight: 5),
      TweenSequenceItem(tween: Tween(begin: 0.9, end: 1.0), weight: 40),
    ]).animate(_dotBounceController);

    _dotRotationAnimation = Tween<double>(begin: 0, end: 4 * 3.14159).animate(
      CurvedAnimation(parent: _dotBounceController, curve: Curves.easeOutCubic),
    );
  }

  Future<void> _startDotFall() async {
    if (_dotHasFallen) return;

    // Phase 1: Fall
    await _dotFallController.forward();

    // Phase 2: Bounce and roll
    await _dotBounceController.forward();

    // Mark as fallen and trigger rebuild to update ActiveSkinBadge
    if (mounted) {
      setState(() {
        _dotHasFallen = true;
      });
    }
  }

  void _listenForHeading() {
    try {
      _headingSubscription = FlutterCompass.events?.listen((event) {
        final value = event.heading;
        if (value == null) return;
        _fallbackTimer?.cancel();
        _onHeadingChanged((value + 360) % 360);
      });

      if (_headingSubscription == null) {
        _startSimulatedHeading();
      }
    } catch (_) {
      _startSimulatedHeading();
    }
  }

  void _startSimulatedHeading() {
    _fallbackTimer?.cancel();
    _fallbackTimer = Timer.periodic(const Duration(milliseconds: 1400), (_) {
      _simulatedHeading = (_simulatedHeading + 27) % 360;
      _onHeadingChanged(_simulatedHeading);
    });
  }

  Future<void> _onHeadingChanged(double heading) async {
    final normalized = heading % 360;
    final nextDirection = directionLabelFromDegrees(normalized);
    final changed = nextDirection != _lastDirection;

    if (!mounted) return;
    setState(() {
      _heading = normalized;
      _direction = nextDirection;
    });

    if (changed) {
      _lastDirection = nextDirection;
      final settings = context.read<CompassSettings>();
      await _triggerFeedback(nextDirection);

      // Update widget when direction changes
      final skin = settings.activeSkin;
      final ringColor = skin.id == 'pearl'
          ? const Color(0xFFEBC072)
          : skin.id == 'ice-glass'
              ? const Color(0xFFD4D9E0)
              : skin.id == 'carbon'
                  ? const Color(0xFF777673)
                  : skin.id == 'crimson'
                      ? const Color(0xFF8E1C21)
                      : skin.id == 'indigo'
                          ? const Color(0xFF5A5FA2)
                          : const Color(0xFFE7DFD0);
      updateWidget(
        heading: normalized,
        direction: nextDirection,
        skin: skin,
        ringColor: ringColor,
        isPremium: settings.hasPremiumAccess,
      );
    }
  }

  Future<void> _triggerFeedback(String direction) async {
    final settings = context.read<CompassSettings>();
    if (settings.hapticsEnabled) {
      if (_cardinalDirections.contains(direction)) {
        await HapticFeedback.mediumImpact();
      } else {
        await HapticFeedback.lightImpact();
      }
    }
    if (settings.soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  @override
  void dispose() {
    _headingSubscription?.cancel();
    _fallbackTimer?.cancel();
    _revealController.dispose();
    _dotFallController.dispose();
    _dotBounceController.dispose();
    super.dispose();
  }

  Future<void> _openSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (_) => const CompassSettingsSheet(),
    );
  }

  Future<void> _openSkinGallery() async {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SkinsGalleryPage(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<CompassSettings>();
    final minimalActive =
        settings.minimalMode && settings.hasPremiumAccess;
    final skin = settings.activeSkin;
    final textColor = skin.id == 'pearl'
        ? const Color(0xFF524F34)
        : skin.id == 'ice-glass'
            ? const Color(0xFF8393A0)
            : skin.id == 'carbon'
                ? const Color(0xFF737267)
                : skin.prefersLightContent
                    ? Colors.black87
                    : _warmLetter.withOpacity(0.92);

    return Scaffold(
      backgroundColor: skin.backgroundColor,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          gradient: skin.backgroundGradient,
          color: skin.backgroundGradient == null ? skin.backgroundColor : null,
          boxShadow: const [
            BoxShadow(
              color: Colors.black,
              blurRadius: 40,
              spreadRadius: -20,
              offset: Offset(0, 40),
            ),
          ],
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (skin.backgroundAsset != null)
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = skin.backgroundScale;
                    final width = constraints.maxWidth / scale;
                    final height = constraints.maxHeight / scale;
                    return Center(
                      child: ClipRect(
                        child: SizedBox(
                          width: width,
                          height: height,
                          child: Image.asset(
                            skin.backgroundAsset!,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            if (skin.backgroundAsset != null && skin.backgroundOverlay != null)
              Positioned.fill(
                child: ColoredBox(color: skin.backgroundOverlay!),
              ),
            // Vignette removed for a clean background
            if (skin.textureOpacity > 0)
              SkinTextureOverlay(opacity: skin.textureOpacity),
            if (!minimalActive)
              Align(
                alignment: Alignment.center,
                child: CompassBackdrop(
                  heading: _heading ?? 0,
                  size: MediaQuery.of(context).size.shortestSide * 0.78,
                  showMarker: settings.showDot,
                  markerColor: skin.id == 'minimalist-light'
                      ? skin.letterColor
                      : skin.id == 'pearl'
                          ? skin.letterColor
                          : skin.id == 'ice-glass'
                              ? const Color(0xFFA6CFE5)
                              : skin.id == 'carbon'
                                  ? const Color(0xFFA1A094)
                                  : skin.id == 'crimson'
                                      ? const Color(0xFFF6F5EB)
                                      : skin.id == 'indigo'
                                          ? const Color(0xFF6C75CC)
                                          : const Color(0xFFFF4B4B),
                  ringColor: skin.id == 'pearl'
                      ? const Color(0xFFEBC072)
                      : skin.id == 'ice-glass'
                          ? const Color(0xFFD4D9E0)
                          : skin.id == 'carbon'
                              ? const Color(0xFF777673)
                              : skin.id == 'crimson'
                                  ? const Color(0xFF8E1C21)
                                  : skin.id == 'indigo'
                                      ? const Color(0xFF5A5FA2)
                                      : _ringTint,
                  skinId: skin.id,
                  playCalibration: true,
                  onCalibrationComplete: () {
                    // Reveal the direction letters after calibration
                    if (!_hasFirstReading && mounted) {
                      _hasFirstReading = true;
                      _revealController.forward();
                    }
                  },
                ),
              ),
            SafeArea(
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.center,
                    child: AnimatedBuilder(
                      animation: _revealAnimation,
                      builder: (context, child) {
                        return Opacity(
                          opacity: _revealAnimation.value,
                          child: Transform.scale(
                            scale: 0.85 + (_revealAnimation.value * 0.15),
                            child: child,
                          ),
                        );
                      },
                      child: CompassReadout(
                        direction: _direction,
                        degrees: settings.showDegrees ? _heading : null,
                        skin: skin,
                      ),
                    ),
                  ),
                  if (minimalActive)
                    Positioned(
                      top: 24,
                      right: 16,
                      child: IconButton(
                        icon: Icon(Icons.tune_rounded, color: textColor),
                        onPressed: _openSettingsSheet,
                      ),
                    ),
                  if (!minimalActive)
                    Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(28, 32, 28, 14),
                          child: Row(
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '(fun) Compass',
                                    style: _bodyTextStyle(
                                      fontSize: 22,
                                      color: textColor.withOpacity(0.92),
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  Text(
                                    'Typographic navigation',
                                    style: _bodyTextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13,
                                      letterSpacing: 1.6,
                                      color: textColor.withOpacity(0.6),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    skin.name,
                                    style: _bodyTextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                      letterSpacing: 2,
                                      color: textColor.withOpacity(0.72),
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Tooltip(
                                message: 'Settings & skins',
                                child: IconButton(
                                  icon: Icon(Icons.tune_rounded, color: textColor),
                                  onPressed: _openSettingsSheet,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        if (!settings.hasPremiumAccess)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: ActiveSkinBadge(
                              skin: skin,
                              locked: skin.isPremium && !settings.hasPremiumAccess,
                              onTap: () {
                                _openSettingsSheet();
                              },
                              onGalleryTap: _openSkinGallery,
                              dotHasFallen: _dotHasFallen,
                            ),
                          ),
                      ],
                    ),
                  // Animated falling dot - only show for non-premium users
                  if (!settings.hasPremiumAccess && !minimalActive)
                    AnimatedBuilder(
                      animation: Listenable.merge([_dotFallController, _dotBounceController]),
                      builder: (context, child) {
                        // Calculate positions
                        final safeTop = MediaQuery.of(context).padding.top;
                        final screenHeight = MediaQuery.of(context).size.height;
                        final screenWidth = MediaQuery.of(context).size.width;

                        // Start: after "(fun) Compass" text
                        // Title padding: fromLTRB(28, 32, 28, 14), fontSize 22
                        // "(fun) Compass" is about 150px wide, dot should be after it
                        final startTop = safeTop + 32 + 4; // safe area + padding + center with text
                        const startLeft = 28.0 + 155.0; // padding + full title width + small gap

                        // Banner position calculations using BOTTOM positioning
                        // Banner: 24px outer padding + ~71px banner height (18 top + 35 content + 18 bottom)
                        // Center = 24 + 35.5 - 10 (half dot) = ~50 from screen bottom
                        const bannerFinalBottom = 24.0 + 25.0; // final position: vertically centered in banner
                        const bannerTopBottom = 24.0 + 71.0 + 10.0; // top of banner + offset for bounce
                        final endLeft = screenWidth - 24 - 44; // final X position (right side inside banner)

                        // Phase 1: Fall VERTICALLY from title to top of banner
                        final fallProgress = _dotFallYAnimation.value;
                        // Calculate starting bottom (from startTop)
                        final startBottom = screenHeight - startTop - 20; // 20 = dot size
                        // Fall target: top of banner
                        final fallTargetBottom = bannerTopBottom;
                        // Interpolate bottom position during fall
                        final fallBottom = startBottom - (startBottom - fallTargetBottom) * fallProgress;

                        // Phase 2: Bounce and roll right, settling into banner
                        final rollProgress = _dotRollXAnimation.value;
                        final bounceY = _dotBounceYAnimation.value; // negative = up, positive = down

                        // X: starts at startLeft, rolls to endLeft during phase 2
                        final rollX = startLeft + (endLeft - startLeft) * rollProgress;

                        // Bottom: settle from bannerTopBottom to bannerFinalBottom while bouncing
                        final settleBottom = bannerTopBottom - (bannerTopBottom - bannerFinalBottom) * rollProgress;

                        // Combine phases
                        final isDoneFalling = _dotFallController.isCompleted;
                        final finalLeft = isDoneFalling ? rollX : startLeft;
                        // bounceY is negative when going up, so subtract it from bottom to move up
                        final finalBottom = isDoneFalling
                            ? settleBottom - bounceY  // settling + bounce (subtract negative = add)
                            : fallBottom;

                        return Positioned(
                          bottom: finalBottom,
                          left: finalLeft,
                          child: Transform.rotate(
                            angle: _dotRotationAnimation.value,
                            child: Transform.scale(
                              scaleY: _dotSquashAnimation.value,
                              scaleX: 2 - _dotSquashAnimation.value,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE53935),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withOpacity(0.6),
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CompassBackdrop extends StatefulWidget {
  const CompassBackdrop({
    super.key,
    required this.heading,
    required this.size,
    this.showMarker = true,
    this.markerColor = const Color(0xFFFF4B4B),
    this.ringColor = _ringTint,
    this.skinId = 'default',
    this.playCalibration = false,
    this.onCalibrationComplete,
  });

  final double heading;
  final double size;
  final bool showMarker;
  final Color markerColor;
  final Color ringColor;
  final String skinId;
  final bool playCalibration;
  final VoidCallback? onCalibrationComplete;

  @override
  State<CompassBackdrop> createState() => _CompassBackdropState();
}

class _CompassBackdropState extends State<CompassBackdrop>
    with TickerProviderStateMixin {
  late List<_RingSpec> _rings;
  late final List<AnimationController> _controllers;

  // Calibration animation
  late AnimationController _calibrationController;
  late Animation<double> _calibrationSpinAnimation;
  late Animation<double> _calibrationOpacityAnimation;
  bool _calibrationPlayed = false;
  bool _skipFadeIn = false; // Skip fade-in during skin change replays

  @override
  void initState() {
    super.initState();
    _rings = _generateRings(widget.ringColor);
    _controllers = [
      AnimationController(vsync: this, duration: const Duration(seconds: 46)),
      AnimationController(vsync: this, duration: const Duration(seconds: 58)),
      AnimationController(vsync: this, duration: const Duration(seconds: 72)),
      AnimationController(vsync: this, duration: const Duration(seconds: 84)),
      AnimationController(vsync: this, duration: const Duration(seconds: 96)),
    ];

    // Calibration spin animation (smooth 6 second spin)
    _calibrationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6000),
    );

    // Smooth continuous spin that gradually slows down
    // Uses a single deceleration curve for smooth feel
    _calibrationSpinAnimation = CurvedAnimation(
      parent: _calibrationController,
      // Custom curve: starts fast, very gradually slows
      curve: Curves.easeOutQuart,
    ).drive(Tween<double>(begin: 0.0, end: 18.85)); // ~3 full rotations (1080°)

    // Opacity: fade in smoothly at start, then hold
    _calibrationOpacityAnimation = TweenSequence<double>([
      // Fade in from 0 to 1 in first 15%
      TweenSequenceItem(
        tween: Tween(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 15,
      ),
      // Hold at full opacity
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.0),
        weight: 85,
      ),
    ]).animate(_calibrationController);

    if (widget.playCalibration) {
      // Start calibration immediately - rings fade in while spinning
      _startCalibration();
    } else {
      // Skip calibration - set to end state and start normal rotation
      _calibrationController.value = 1.0;
      _startNormalRotation();
    }
  }

  void _startNormalRotation() {
    _controllers[0].repeat();
    _controllers[1].repeat(reverse: true);
    _controllers[2].repeat();
    _controllers[3].repeat(reverse: true);
    _controllers[4].repeat();
  }

  bool _listenerAdded = false;

  Future<void> _startCalibration() async {
    if (_calibrationPlayed) return;
    _calibrationPlayed = true;

    // Start normal rotation early (at 70% through calibration)
    // so it blends smoothly with the slowing calibration spin
    if (!_listenerAdded) {
      _listenerAdded = true;
      _calibrationController.addListener(() {
        if (_calibrationController.value >= 0.7 && !_controllers[0].isAnimating) {
          _startNormalRotation();
        }
      });
    }

    // Run calibration animation
    await _calibrationController.forward();

    // Notify parent when complete
    widget.onCalibrationComplete?.call();
  }

  /// Replay the calibration spin animation (called when skin changes)
  void replayCalibration() {
    // Reset calibration state
    _calibrationPlayed = false;
    _skipFadeIn = true; // Keep rings visible during replay

    // Reset the calibration controller
    _calibrationController.reset();

    // Stop normal rotation temporarily
    for (final c in _controllers) {
      c.stop();
      c.value = 0;
    }

    // Start calibration again after a frame to ensure state is updated
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _startCalibration();
      }
    });
  }

  @override
  void didUpdateWidget(covariant CompassBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Update rings if color changed
    if (oldWidget.ringColor != widget.ringColor) {
      setState(() {
        _rings = _generateRings(widget.ringColor);
      });
    }
    // Replay calibration when skin changes (by ID, not just color)
    if (oldWidget.skinId != widget.skinId) {
      setState(() {
        _rings = _generateRings(widget.ringColor);
      });
      replayCalibration();
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    _calibrationController.dispose();
    super.dispose();
  }

  List<_RingSpec> _generateRings(Color baseColor) {
    final rnd = math.Random(42);
    final isPearl = baseColor.value == const Color(0xFFEBC072).value;
    final isCrimson = baseColor.value == const Color(0xFF8E1C21).value;
    final isIce = baseColor.value == const Color(0xFFD4D9E0).value;
    return [
      _RingSpec(
        radiusFactor: 0.54 + rnd.nextDouble() * 0.012, // inner ring around text
        color: baseColor.withOpacity(
          isPearl
              ? 0.82
              : isIce
                  ? 0.55
                  : isCrimson
                      ? 0.5
                      : 0.24,
        ), // more visible
        segments: _buildSegments(rnd, minSweep: 16, maxSweep: 32, gap: 14),
        clockwise: true,
        strokeBase: 0.82,
      ),
      _RingSpec(
        radiusFactor: 0.72 + rnd.nextDouble() * 0.016, // tighter gap from ring 1
        color: baseColor.withOpacity(
          isPearl
              ? 0.76
              : isIce
                  ? 0.5
                  : isCrimson
                      ? 0.45
                      : 0.24,
        ),
        segments: _buildSegments(rnd, minSweep: 14, maxSweep: 28, gap: 18),
        clockwise: false,
        strokeBase: 0.74,
      ),
      _RingSpec(
        radiusFactor: 1.02 + rnd.nextDouble() * 0.018, // bigger jump for airy feel
        color: baseColor.withOpacity(
          isPearl
              ? 0.68
              : isIce
                  ? 0.44
                  : isCrimson
                      ? 0.38
                      : 0.2,
        ),
        segments: _buildSegments(rnd, minSweep: 12, maxSweep: 26, gap: 22),
        clockwise: true,
        strokeBase: 0.7,
      ),
      _RingSpec(
        radiusFactor: 1.30 + rnd.nextDouble() * 0.02, // uneven spacing
        color: baseColor.withOpacity(
          isPearl
              ? 0.58
              : isIce
                  ? 0.38
                  : isCrimson
                      ? 0.32
                      : 0.16,
        ),
        segments: _buildSegments(rnd, minSweep: 14, maxSweep: 28, gap: 26),
        clockwise: false,
        strokeBase: 0.62,
      ),
      _RingSpec(
        radiusFactor: 1.70 + rnd.nextDouble() * 0.02, // far outer ring, very airy
        color: baseColor.withOpacity(
          isPearl
              ? 0.5
              : isIce
                  ? 0.32
                  : isCrimson
                      ? 0.28
                      : 0.14,
        ), // still subtle but visible
        segments: _buildSegments(rnd, minSweep: 16, maxSweep: 30, gap: 32),
        clockwise: true,
        strokeBase: 0.58,
      ),
    ];
  }

  List<_ArcSegment> _buildSegments(
    math.Random rnd, {
    required double minSweep,
    required double maxSweep,
    required double gap,
  }) {
    final segments = <_ArcSegment>[];
    double angle = 0;
    int pieces = 0;
    while (angle < 360 && pieces < 2) {
      final sweep = minSweep + rnd.nextDouble() * (maxSweep - minSweep);
      final stroke = 1.1 + rnd.nextDouble() * 0.9;
      final opacity = 0.62 + rnd.nextDouble() * 0.2; // segment alpha; final alpha set in painter
      segments.add(_ArcSegment(
        startDeg: angle,
        sweepDeg: sweep.clamp(120, 240),
        strokeWidth: stroke,
        opacity: opacity,
      ));
      angle += sweep + gap + rnd.nextDouble() * gap * 1.6;
      pieces++;
    }
    return segments;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([..._controllers, _calibrationController]),
            builder: (_, __) {
              final rotations = <double>[];
              // Add calibration spin offset to all rings
              final calibrationSpin = _calibrationSpinAnimation.value;

              for (var i = 0; i < _rings.length; i++) {
                final direction = _rings[i].clockwise ? 1.0 : -1.0;
                // Combine normal rotation with calibration offset
                final normalRotation = _controllers[i].value * math.pi * 2 * direction;
                // Apply calibration spin with alternating direction per ring
                final calibrationRotation = calibrationSpin * (i.isEven ? 1.0 : -1.0);
                rotations.add(normalRotation + calibrationRotation);
              }
              // Use full opacity during skin change replays, otherwise use animated opacity
              final opacity = _skipFadeIn ? 1.0 : _calibrationOpacityAnimation.value.clamp(0.0, 1.0);
              return Opacity(
                opacity: opacity,
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: _RingsPainter(
                    rings: _rings,
                    rotations: rotations,
                  ),
                ),
              );
            },
          ),
          if (widget.showMarker)
            Positioned.fill(
              child: CustomPaint(
                painter: _NorthMarkerPainter(
                  heading: widget.heading,
                  color: widget.markerColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RingSpec {
  _RingSpec({
    required this.radiusFactor,
    required this.color,
    required this.segments,
    required this.clockwise,
    required this.strokeBase,
  });

  final double radiusFactor;
  final Color color;
  final List<_ArcSegment> segments;
  final bool clockwise;
  final double strokeBase;
}

class _ArcSegment {
  _ArcSegment({
    required this.startDeg,
    required this.sweepDeg,
    required this.strokeWidth,
    required this.opacity,
  });

  final double startDeg;
  final double sweepDeg;
  final double strokeWidth;
  final double opacity;
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({
    required this.rings,
    required this.rotations,
  });

  final List<_RingSpec> rings;
  final List<double> rotations;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;

    for (var i = 0; i < rings.length; i++) {
      final ring = rings[i];
      final rotation = rotations[i];

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(rotation);

      for (final seg in ring.segments) {
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring.strokeBase * seg.strokeWidth
          ..strokeCap = StrokeCap.round
          ..color = ring.color.withOpacity(
            (ring.color.opacity * seg.opacity).clamp(0.0, 1.0),
          );

        final rect = Rect.fromCircle(
          center: Offset.zero,
          radius: radius * ring.radiusFactor,
        );
        final start = seg.startDeg * math.pi / 180;
        final sweep = seg.sweepDeg * math.pi / 180;
        final path = Path()..addArc(rect, start, sweep);
        canvas.drawPath(path, paint);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter oldDelegate) {
    return oldDelegate.rotations != rotations;
  }
}

class _NorthMarkerPainter extends CustomPainter {
  _NorthMarkerPainter({required this.heading, required this.color});

  final double heading;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final markerColor = color;
    final angleRad = (-heading - 90) * math.pi / 180;

    final dotCenter = center + Offset.fromDirection(angleRad, radius * 1.03);
    final dotPaint = Paint()..color = markerColor;
    canvas.drawCircle(dotCenter, 3.5, dotPaint);

    final glowPaint = Paint()
      ..color = markerColor.withOpacity(0.5)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(dotCenter, 7, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _NorthMarkerPainter oldDelegate) {
    return oldDelegate.heading != heading;
  }
}
class CompassReadout extends StatelessWidget {
  const CompassReadout({
    super.key,
    required this.direction,
    required this.skin,
    this.degrees,
  });

  final String direction;
  final double? degrees;
  final CompassSkin skin;

  @override
  Widget build(BuildContext context) {
    final shortest = MediaQuery.of(context).size.shortestSide;
    final baseSize = shortest * 0.36 * skin.letterScale;
    final degreeSize = baseSize * 0.25;
    final degreeColor = skin.degreeColor ??
        (skin.prefersLightContent
            ? Colors.black.withOpacity(0.75)
            : _warmGrey);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: skin.animationDuration,
          switchInCurve: skin.animationCurve,
          switchOutCurve: Curves.easeInOut,
          transitionBuilder: (child, animation) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: skin.animationCurve,
              reverseCurve: Curves.easeInOut,
            );
            return FadeTransition(
              opacity: curved,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
                child: child,
              ),
            );
          },
            child: PremiumLetterText(
              key: ValueKey<String>(direction),
              label: direction,
              skin: skin,
              fontSize: baseSize,
              colorOverride: skin.id == 'pearl'
                  ? const Color(0xFFEAC978)
                  : skin.id == 'ice-glass'
                      ? const Color(0xFF86ACC8)
                      : skin.id == 'carbon'
                          ? const Color(0xFF737267)
                          : null,
            ),
          ),
        if (degrees != null) const SizedBox(height: 4),
        if (degrees != null)
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: child,
            ),
          child: PremiumDegreeLabel(
            key: ValueKey<int>(degrees!.round()),
            degrees: degrees!,
            skin: skin,
            fontSize: degreeSize,
            colorOverride: degreeColor,
          ),
        ),
      ],
    );
  }
}

class PremiumLetterText extends StatelessWidget {
  const PremiumLetterText({
    super.key,
    required this.label,
    required this.skin,
    required this.fontSize,
    this.colorOverride,
  });

  final String label;
  final CompassSkin skin;
  final double fontSize;
  final Color? colorOverride;

  @override
  Widget build(BuildContext context) {
    final style = _displayTextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w800,
      letterSpacing: skin.letterSpacing,
      shadows: [
        Shadow(
          color: Colors.black.withOpacity(0.32),
          blurRadius: fontSize * 0.08,
          offset: Offset(0, fontSize * 0.06),
        ),
        ...skin.textShadows,
      ],
      color: colorOverride ??
          (skin.letterGradient == null ? skin.letterColor : Colors.white),
    );

    Widget textWidget;

    switch (skin.rendering) {
      case CompassLetterRendering.outline:
        final strokePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = skin.letterStrokeWidth
          ..color = skin.letterStrokeColor.withOpacity(0.9);
        final fillPaint = Paint()
          ..style = PaintingStyle.fill
          ..color = skin.letterColor;
        textWidget = Stack(
          alignment: Alignment.center,
          children: [
            Text(
              label,
              style: style.copyWith(foreground: strokePaint),
            ),
            Text(
              label,
              style: style.copyWith(foreground: fillPaint, shadows: skin.textShadows),
            ),
          ],
        );
        break;
      default:
        textWidget = Text(label, style: style);
        break;
    }

    if (skin.rendering == CompassLetterRendering.neon) {
      textWidget = DecoratedBox(
        decoration: BoxDecoration(boxShadow: [
          BoxShadow(
            color: skin.letterColor.withOpacity(0.65),
            blurRadius: fontSize * 0.12,
            spreadRadius: fontSize * 0.02,
          ),
        ]),
        child: textWidget,
      );
    }

    if (skin.letterGradient != null) {
      textWidget = ShaderMask(
        shaderCallback: (rect) => skin.letterGradient!.createShader(rect),
        blendMode: BlendMode.srcIn,
        child: textWidget,
      );
    }

    Widget layeredText = textWidget;

    // Keep pearl and ice-glass letters clean; skip extra dark overlays/highlights
    final skipOverlays = skin.id == 'pearl' || skin.id == 'ice-glass';

    if (!skipOverlays &&
        skin.enableInnerHighlight &&
        skin.innerHighlightOpacity > 0) {
      layeredText = Stack(
        alignment: Alignment.center,
        children: [
          layeredText,
          IgnorePointer(
            child: ShaderMask(
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  skin.innerHighlightColor
                      .withOpacity(skin.innerHighlightOpacity),
                  Colors.transparent,
                ],
              ).createShader(rect),
              blendMode: BlendMode.srcIn,
              child: Text(
                label,
                style: style.copyWith(
                  color: Colors.white.withOpacity(skin.innerHighlightOpacity),
                  shadows: const [],
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (!skipOverlays) {
      layeredText = Stack(
        alignment: Alignment.center,
        children: [
          layeredText,
          IgnorePointer(
            child: ShaderMask(
              shaderCallback: (rect) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black54],
              ).createShader(rect),
              blendMode: BlendMode.srcATop,
              child: Text(
                label,
                style: style.copyWith(
                  color: Colors.black.withOpacity(0.22),
                  shadows: const [],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return layeredText;
  }
}

class PremiumDegreeLabel extends StatelessWidget {
  const PremiumDegreeLabel({
    super.key,
    required this.degrees,
    required this.skin,
    required this.fontSize,
    this.colorOverride,
  });

  final double degrees;
  final CompassSkin skin;
  final double fontSize;
  final Color? colorOverride;

  @override
  Widget build(BuildContext context) {
    return Text(
      '${degrees.round()}°',
      style: _bodyTextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        letterSpacing: 3.5,
        color: colorOverride ??
            (skin.prefersLightContent
                ? Colors.black.withOpacity(0.75)
                : _warmGrey),
        shadows: [
          Shadow(
            color: (colorOverride ?? Colors.black).withOpacity(0.22),
            offset: Offset(0, fontSize * 0.07),
            blurRadius: fontSize * 0.12,
          ),
        ],
      ),
    );
  }
}

class ActiveSkinBadge extends StatefulWidget {
  const ActiveSkinBadge({
    super.key,
    required this.skin,
    required this.locked,
    required this.onTap,
    required this.onGalleryTap,
    this.dotHasFallen = false,
  });

  final CompassSkin skin;
  final bool locked;
  final VoidCallback onTap;
  final VoidCallback onGalleryTap;
  final bool dotHasFallen; // True when dot has arrived at its final position

  @override
  State<ActiveSkinBadge> createState() => _ActiveSkinBadgeState();
}

class _ActiveSkinBadgeState extends State<ActiveSkinBadge>
    with TickerProviderStateMixin {
  // Pulse animation
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  // Shine sweep animation
  late AnimationController _shineController;
  late Animation<double> _shineAnimation;

  @override
  void initState() {
    super.initState();

    // Pulse animation (subtle scale)
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _pulseAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.02), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.02, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    // Shine sweep animation
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    );

    _shineAnimation = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _shineController, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(covariant ActiveSkinBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Start pulse and shine animations when dot has fallen
    if (widget.dotHasFallen && !oldWidget.dotHasFallen) {
      _startAnimations();
    }
  }

  Future<void> _startAnimations() async {
    // Start pulse loop
    if (mounted) _pulseController.repeat();

    // Start shine loop with delay between sweeps
    _runShineLoop();
  }

  Future<void> _runShineLoop() async {
    while (mounted) {
      await Future.delayed(const Duration(milliseconds: 3000));
      if (mounted) {
        _shineController.reset();
        await _shineController.forward();
      }
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _shineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Banner with pulse animation
        AnimatedBuilder(
          animation: Listenable.merge([_pulseController, _shineController]),
          builder: (context, child) {
            return Transform.scale(
              scale: _pulseAnimation.value,
              child: child,
            );
          },
          child: GestureDetector(
            onTap: widget.onTap,
            child: Stack(
              children: [
                // Main banner container
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFFB347), Color(0xFFFF7E5F)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.5),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.28),
                        blurRadius: 40,
                        spreadRadius: -6,
                        offset: const Offset(0, 28),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '(fun) Compass+',
                            style: _bodyTextStyle(
                              fontSize: 17,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Unlock all skins and features',
                            style: _bodyTextStyle(
                              fontWeight: FontWeight.w500,
                              letterSpacing: 1.4,
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.85),
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // Show static dot only after it has fallen into place
                      // (The animated dot is rendered in CompassHomePage)
                      const SizedBox(width: 22, height: 22),
                    ],
                  ),
                ),
                // Shine overlay
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _shineController,
                    builder: (context, _) {
                      return IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: LinearGradient(
                              begin: Alignment(_shineAnimation.value - 1, 0),
                              end: Alignment(_shineAnimation.value, 0),
                              colors: [
                                Colors.transparent,
                                Colors.white.withOpacity(0.25),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.5, 1.0],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class CompassSettingsSheet extends StatelessWidget {
  const CompassSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<CompassSettings>();
    final previewSkins = settings.skins;

    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.9),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(40)),
          border: Border.all(color: Colors.white10, width: 1),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 64,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                children: [
                  CompassSubscriptionCard(
                    title: '(fun) Compass+',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SubscriptionPage(),
                        ),
                      );
                    },
                    hasPremium: settings.hasPremiumAccess,
                  ),
                  const SizedBox(height: 24),
                  SectionHeader(title: 'Skins Gallery'),
                  GridView.builder(
                    itemCount: previewSkins.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.85,
                    ),
                    itemBuilder: (context, index) {
                      final skin = previewSkins[index];
                      final locked =
                          skin.isPremium && !settings.hasPremiumAccess;
                      return SkinPreviewCard(
                        skin: skin,
                        selected: skin.id == settings.activeSkin.id,
                        locked: locked,
                        onTap: () {
                          if (locked) return;
                          settings.selectSkin(skin);
                          // Close settings sheet to show compass with new skin
                          Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  SectionHeader(title: 'Behavior'),
                  ToggleTile(
                    title: 'Sound (Compass+)',
                    subtitle: 'Soft magnetic tick on changes',
                    value: settings.soundEnabled,
                    onChanged: settings.hasPremiumAccess ? settings.toggleSound : null,
                  ),
                  ToggleTile(
                    title: 'Haptics (Compass+)',
                    subtitle: 'Subtle taps + pops on cardinal points',
                    value: settings.hapticsEnabled,
                    onChanged: settings.hasPremiumAccess ? settings.toggleHaptics : null,
                  ),
                  ToggleTile(
                    title: 'Degrees (Compass+)',
                    subtitle: 'Tiny numeric readout under the letters',
                    value: settings.showDegrees,
                    onChanged: settings.hasPremiumAccess ? settings.toggleDegrees : null,
                  ),
                  ToggleTile(
                    title: 'North dot (Compass+)',
                    subtitle: 'Show the little dot pointing to north',
                    value: settings.showDot,
                    onChanged: settings.hasPremiumAccess ? settings.toggleDot : null,
                  ),
                  ToggleTile(
                    title: 'Minimal view (Compass+)',
                    subtitle: 'Hide labels, rings, and marker – keep heading only',
                    value: settings.hasPremiumAccess ? settings.minimalMode : false,
                    onChanged: settings.hasPremiumAccess
                        ? settings.toggleMinimalMode
                        : null,
                  ),
                  const SizedBox(height: 24),
                  SectionHeader(title: 'Widgets'),
                  WidgetPreviewTile(
                    isPremium: settings.hasPremiumAccess,
                    onTap: () {
                      if (!settings.hasPremiumAccess) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SubscriptionPage(),
                          ),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        if (await _inAppReview.isAvailable()) {
                          _inAppReview.requestReview();
                        } else {
                          // Fallback: open App Store page
                          _inAppReview.openStoreListing(appStoreId: ''); // Add your App Store ID when available
                        }
                      },
                      icon: const Icon(Icons.star_border_rounded),
                      label: Text(
                        'Rate app',
                        style: _bodyTextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => launchUrl(Uri.parse(_privacyUrl)),
                        child: Text(
                          'Privacy Policy',
                          style: _bodyTextStyle(color: Colors.white60),
                        ),
                      ),
                      const SizedBox(width: 16),
                      TextButton(
                        onPressed: () => launchUrl(Uri.parse(_termsUrl)),
                        child: Text(
                          'Terms of Use',
                          style: _bodyTextStyle(color: Colors.white60),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: _bodyTextStyle(
          letterSpacing: 3,
          color: Colors.white70,
        ),
      ),
    );
  }
}

class SkinPreviewCard extends StatelessWidget {
  const SkinPreviewCard({
    super.key,
    required this.skin,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final CompassSkin skin;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor =
        selected ? Colors.white : Colors.white.withOpacity(0.15);
    final rarityColor = () {
      switch (skin.category) {
        case SkinCategory.common:
          return Colors.grey;
        case SkinCategory.rare:
          return Colors.lightBlueAccent;
        case SkinCategory.epic:
          return Colors.purpleAccent;
        case SkinCategory.legendary:
          return Colors.orangeAccent;
        default:
          return Colors.white70;
      }
    }();

    return GestureDetector(
      onTap: () {
        if (locked) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Unlock skins with Compass+.'),
            ),
          );
          return;
        }
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: (skin.id == 'pearl' || skin.id == 'ice-glass' || skin.id == 'slate' || skin.id == 'carbon')
                        ? null
                        : skin.backgroundGradient,
                    color: skin.id == 'pearl'
                        ? const Color(0xFFE1C073)
                        : skin.id == 'ice-glass'
                            ? const Color(0xFF88A1B8)
                            : skin.backgroundColor,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: borderColor, width: selected ? 2 : 1),
                    image: skin.id == 'slate'
                        ? const DecorationImage(
                            image: AssetImage('assets/backgrounds/Slate_BG.jpg'),
                            fit: BoxFit.cover,
                          )
                        : skin.id == 'carbon'
                            ? const DecorationImage(
                                image: AssetImage('assets/backgrounds/Carbon.jpg'),
                                fit: BoxFit.cover,
                              )
                            : null,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: locked
                      ? Center(
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.4),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.lock_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              skin.name,
              style: _bodyTextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontSize: 12,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              skin.category.label,
              style: _bodyTextStyle(
                color: rarityColor,
                letterSpacing: 1.3,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
          ],
        ),
      ),
    );
  }
}

class ToggleTile extends StatelessWidget {
  const ToggleTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
      activeTrackColor: Colors.orange,
      dense: true,
      title: Text(
        title,
        style: _bodyTextStyle(),
      ),
      subtitle: Text(
        subtitle,
        style: _bodyTextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white70),
      ),
    );
  }
}

class CompassSubscriptionCard extends StatefulWidget {
  const CompassSubscriptionCard({
    super.key,
    this.title = '(fun) Compass+',
    required this.onTap,
    required this.hasPremium,
  });

  final String title;
  final VoidCallback onTap;
  final bool hasPremium;

  @override
  State<CompassSubscriptionCard> createState() => _CompassSubscriptionCardState();
}

class _CompassSubscriptionCardState extends State<CompassSubscriptionCard>
    with TickerProviderStateMixin {
  late AnimationController _entranceController;
  late Animation<double> _titleFadeAnimation;
  late Animation<Offset> _titleSlideAnimation;
  late Animation<double> _dotScaleAnimation;
  late Animation<double> _subtitleFadeAnimation;
  late Animation<Offset> _subtitleSlideAnimation;
  late Animation<double> _bannerFadeAnimation;

  late AnimationController _shineController;
  late Animation<double> _shineAnimation;

  @override
  void initState() {
    super.initState();

    // Entrance animations
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _titleFadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );
    _titleSlideAnimation = Tween<Offset>(
      begin: const Offset(-0.3, 0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    _dotScaleAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.2, 0.6, curve: Curves.elasticOut),
      ),
    );

    _subtitleFadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.3, 0.7, curve: Curves.easeOut),
      ),
    );
    _subtitleSlideAnimation = Tween<Offset>(
      begin: const Offset(-0.2, 0),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.3, 0.7, curve: Curves.easeOut),
      ),
    );

    _bannerFadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.4, 1.0, curve: Curves.easeOut),
      ),
    );

    // Shine animation (continuous after entrance)
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _shineAnimation = Tween<double>(begin: -1, end: 2).animate(
      CurvedAnimation(parent: _shineController, curve: Curves.easeInOut),
    );

    // Delay entrance animation to let modal sheet appear first
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        _entranceController.forward().then((_) {
          // Start shine loop after entrance
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) _shineController.repeat();
          });
        });
      }
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _shineController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_entranceController, _shineController]),
      builder: (context, child) {
        return GestureDetector(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFFFFF), Color(0xFFF3F3F5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.black.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFFFFFFFF), Color(0xFFF7F7F9)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Animated title
                            SlideTransition(
                              position: _titleSlideAnimation,
                              child: FadeTransition(
                                opacity: _titleFadeAnimation,
                                child: Text(
                                  widget.title,
                                  style: _bodyTextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black,
                                  ),
                                ),
                              ),
                            ),
                            // Animated subtitle
                            SlideTransition(
                              position: _subtitleSlideAnimation,
                              child: FadeTransition(
                                opacity: _subtitleFadeAnimation,
                                child: Text(
                                  widget.hasPremium
                                      ? 'All perks active'
                                      : 'Unlock all features & support our work',
                                  style: _bodyTextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Animated dot
                      ScaleTransition(
                        scale: _dotScaleAnimation,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: const Color(0xFFE53935),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.6),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Animated banner with shine
                FadeTransition(
                  opacity: _bannerFadeAnimation,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
                    child: Stack(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0xFFFFB347), Color(0xFFFF7E5F)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: const [
                                  FeatureChip(label: 'All skins'),
                                  FeatureChip(label: 'Haptics'),
                                  FeatureChip(label: 'Degrees'),
                                  FeatureChip(label: 'North Dot'),
                                  FeatureChip(label: 'Minimal view'),
                                  FeatureChip(label: 'Widgets'),
                                  FeatureChip(label: 'No ads'),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Center(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: Colors.black,
                                  ),
                                  onPressed: widget.onTap,
                                  child: Text(widget.hasPremium ? 'Manage plan' : 'Unlock now'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Shine overlay
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment(_shineAnimation.value - 1, 0),
                                  end: Alignment(_shineAnimation.value, 0),
                                  colors: [
                                    Colors.transparent,
                                    Colors.white.withOpacity(0.3),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.5, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class FeatureChip extends StatelessWidget {
  const FeatureChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: _bodyTextStyle(fontSize: 12, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class WidgetPreviewTile extends StatelessWidget {
  const WidgetPreviewTile({super.key, required this.isPremium, required this.onTap});

  final bool isPremium;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.03),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            // App icon
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFF17191D),
                borderRadius: BorderRadius.circular(16),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  'assets/FunCompassIcon1.png',
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Widgets',
                    style: _bodyTextStyle(fontSize: 16),
                  ),
                  Text(
                    'Big letter + degree widgets with skins.',
                    style:
                        _bodyTextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Colors.white70),
                  ),
                ],
              ),
            ),
            if (!isPremium)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.lock, size: 16, color: Colors.orange),
              ),
          ],
        ),
      ),
    );
  }
}

class SkinsGalleryPage extends StatelessWidget {
  const SkinsGalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<CompassSettings>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Skins'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SubscriptionPage(),
                ),
              );
            },
            child: const Text('Compass+'),
          ),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(20),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.85,
        ),
        itemCount: settings.skins.length,
        itemBuilder: (context, index) {
          final skin = settings.skins[index];
          final locked = skin.isPremium && !settings.hasPremiumAccess;
          return SkinPreviewCard(
            skin: skin,
            selected: skin.id == settings.activeSkin.id,
            locked: locked,
            onTap: () {
              if (locked) return;
              settings.selectSkin(skin);
              // Go back to compass to show new skin with animation
              Navigator.of(context).pop();
            },
          );
        },
      ),
    );
  }
}

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({super.key});

  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  int _selectedPlanIndex = 1; // Default to Annual (index 1)

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<CompassSettings>();
    final perks = const [
      (Icons.palette_rounded, 'All skins', Colors.orange),
      (Icons.vibration, 'Haptics', Colors.white),
      (Icons.history_edu, 'Degrees', Colors.blue),
      (Icons.circle, 'North Dot', Colors.amber),
      (Icons.visibility_off, 'Minimal view', Colors.purple),
      (Icons.widgets_outlined, 'Widgets', Colors.teal),
      (Icons.block, 'No ads', Colors.red),
    ];
    final packages = settings.availablePackages;
    final offeringsLoading = settings.offeringsLoading;
    final isPurchasing = settings.purchaseInProgress;
    final purchaseError = settings.purchaseError;
    final restoreInProgress = settings.restoreInProgress;
    final selectedIndex =
        packages.isEmpty ? -1 : math.min(_selectedPlanIndex, packages.length - 1);
    final selectedPackage = selectedIndex >= 0 ? packages[selectedIndex] : null;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF020203), Color(0xFF0F111C)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFFFFFF), Color(0xFFF3F3F5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white24),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '(fun) Compass+',
                            style: _bodyTextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Unlock all features & support our work.',
                            style: _bodyTextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE53935),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.6),
                          width: 1.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              ...perks.map((perk) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(perk.$1,
                              color: perk.$3,
                              size: 18),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 120,
                          child: Text(
                            perk.$2,
                            style: _bodyTextStyle(fontSize: 15),
                          ),
                        ),
                      ],
                    ),
              )),
              const SizedBox(height: 28),
              if (offeringsLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (packages.isEmpty)
                Column(
                  children: [
                    Text(
                      'No plans are available just yet. Please try again shortly.',
                      textAlign: TextAlign.center,
                      style: _bodyTextStyle(fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () {
                        context.read<CompassSettings>().refreshOfferings();
                      },
                      child: const Text('Refresh'),
                    ),
                  ],
                )
              else
                ...List.generate(
                  packages.length,
                  (i) => PlanCard(
                    package: packages[i],
                    highlighted: selectedIndex == i,
                    onTap: () {
                      setState(() {
                        _selectedPlanIndex = i;
                      });
                    },
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 48),
                ),
                onPressed: selectedPackage == null || isPurchasing
                    ? null
                    : () async {
                        final success = await settings.purchasePackage(selectedPackage);
                        if (success && mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                child: isPurchasing
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        settings.hasPremiumAccess ? 'Manage' : 'Continue',
                        style: _bodyTextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.black,
                        ),
                      ),
              ),
              if (purchaseError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    purchaseError,
                    textAlign: TextAlign.center,
                    style: _bodyTextStyle(fontSize: 13, color: Colors.redAccent),
                  ),
                ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  TextButton(
                    onPressed: restoreInProgress
                        ? null
                        : () async {
                            final restored = await settings.restorePurchases();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  restored
                                      ? 'Purchases restored.'
                                      : 'No previous purchases found.',
                                ),
                              ),
                            );
                          },
                    child: restoreInProgress
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Restore'),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: () => launchUrl(Uri.parse(_privacyUrl)),
                    child: const Text('Privacy'),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: () => launchUrl(Uri.parse(_termsUrl)),
                    child: const Text('Terms'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlanCard extends StatelessWidget {
  const PlanCard({
    super.key,
    required this.package,
    required this.onTap,
    this.highlighted = false,
  });

  final Package package;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final product = package.storeProduct;
    final title =
        product.title.trim().isEmpty ? _formatPackageLabel(package.identifier) : product.title;
    final price = product.priceString.isNotEmpty ? product.priceString : product.price.toString();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          gradient: highlighted
              ? const LinearGradient(
                  colors: [Color(0xFFF6D365), Color(0xFFFDA085)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: highlighted ? null : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: highlighted ? Colors.white : Colors.white12,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: _bodyTextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            Text(
              price,
              style: _bodyTextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  String _formatPackageLabel(String value) {
    final parts = value.split(RegExp(r'[_\\-]+')).where((part) => part.isNotEmpty);
    return parts
        .map((part) => part[0].toUpperCase() + part.substring(1))
        .join(' ')
        .trim();
  }
}

class SkinTextureOverlay extends StatelessWidget {
  const SkinTextureOverlay({super.key, required this.opacity});

  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.white.withOpacity(opacity * 0.05),
              Colors.black.withOpacity(opacity * 0.2),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            tileMode: TileMode.mirror,
          ),
        ),
      ),
    );
  }
}

class CompassSettings extends ChangeNotifier {
  CompassSettings() {
    // Pre-sort skins once at construction (cached)
    final sorted = List<CompassSkin>.from(kCompassSkins);
    sorted.sort((a, b) {
      const order = {
        SkinCategory.common: 0,
        SkinCategory.rare: 1,
        SkinCategory.epic: 2,
        SkinCategory.legendary: 3,
        SkinCategory.artist: 4,
        SkinCategory.secret: 5,
      };
      return (order[a.category] ?? 99).compareTo(order[b.category] ?? 99);
    });
    _sortedSkins = List.unmodifiable(sorted);
    _offeringsLoading = _supportsInAppPurchases;
    _initializeAsync();
  }

  late final List<CompassSkin> _sortedSkins;

  CompassSkin _activeSkin = kCompassSkins.first;
  bool _soundEnabled = true;
  bool _hapticsEnabled = true;
  bool _showDegrees = true;
  bool _minimalMode = false;
  bool _showDot = true;
  SubscriptionTier _tier = SubscriptionTier.free;
  Offerings? _offerings;
  bool _offeringsLoading = false;
  bool _purchaseInProgress = false;
  bool _restoreInProgress = false;
  String? _purchaseError;

  List<CompassSkin> get skins => _sortedSkins;
  CompassSkin get activeSkin => _activeSkin;
  bool get soundEnabled => _soundEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get showDegrees => _showDegrees;
  bool get minimalMode => _minimalMode;
  bool get showDot => _showDot;
  SubscriptionTier get tier => _tier;
  bool get hasPremiumAccess =>
      _tier == SubscriptionTier.plus || _tier == SubscriptionTier.lifetime;
  Offerings? get offerings => _offerings;
  List<Package> get availablePackages =>
      _offerings?.current?.availablePackages ?? <Package>[];
  bool get offeringsLoading => _offeringsLoading;
  bool get purchaseInProgress => _purchaseInProgress;
  bool get restoreInProgress => _restoreInProgress;
  String? get purchaseError => _purchaseError;

  Future<void> _initializeAsync() async {
    if (!_supportsInAppPurchases) return;
    await Future.wait([
      refreshCustomerInfo(),
      refreshOfferings(),
    ]);
  }

  void selectSkin(CompassSkin skin) {
    if (skin.isPremium && !hasPremiumAccess) return;
    _activeSkin = skin;
    notifyListeners();
  }

  void toggleSound(bool value) {
    _soundEnabled = value;
    notifyListeners();
  }

  void toggleHaptics(bool value) {
    _hapticsEnabled = value;
    notifyListeners();
  }

  void toggleDegrees(bool value) {
    _showDegrees = value;
    notifyListeners();
  }

  void toggleDot(bool value) {
    _showDot = value;
    notifyListeners();
  }

  void toggleMinimalMode(bool value) {
    _minimalMode = value;
    notifyListeners();
  }

  Future<void> refreshOfferings() async {
    if (!_supportsInAppPurchases) return;
    _offeringsLoading = true;
    notifyListeners();
    try {
      _offerings = await Purchases.getOfferings();
    } catch (e) {
      _offerings = null;
      debugPrint('Failed to load offerings: $e');
    } finally {
      _offeringsLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshCustomerInfo() async {
    if (!_supportsInAppPurchases) return;
    try {
      final info = await Purchases.getCustomerInfo();
      _applyCustomerInfo(info);
    } catch (e) {
      debugPrint('Failed to refresh customer info: $e');
    }
  }

  Future<bool> purchasePackage(Package package) async {
    if (!_supportsInAppPurchases || _purchaseInProgress) return false;
    _purchaseInProgress = true;
    _purchaseError = null;
    notifyListeners();

    try {
      final result = await Purchases.purchasePackage(package);
      final info = result.customerInfo;
      _purchaseError = null;
      if (info != null) {
        _applyCustomerInfo(info);
        return info.entitlements.active.containsKey(_revenueCatEntitlementId);
      }
      return false;
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code != PurchasesErrorCode.purchaseCancelledError) {
        _purchaseError = e.message ?? 'Purchase failed. Please try again.';
        debugPrint('Purchase failed: $e');
      }
      return false;
    } catch (e) {
      _purchaseError = 'Purchase failed. Please try again.';
      debugPrint('Purchase failed: $e');
      return false;
    } finally {
      _purchaseInProgress = false;
      notifyListeners();
    }
  }

  Future<bool> restorePurchases() async {
    if (!_supportsInAppPurchases || _restoreInProgress) return false;
    _restoreInProgress = true;
    notifyListeners();
    try {
      final info = await Purchases.restorePurchases();
      _applyCustomerInfo(info);
      return info.entitlements.active.containsKey(_revenueCatEntitlementId);
    } catch (e) {
      debugPrint('Failed to restore purchases: $e');
      return false;
    } finally {
      _restoreInProgress = false;
      notifyListeners();
    }
  }

  void upgradeTo(SubscriptionTier tier) {
    if (_tier == tier) return;
    _tier = tier;
    notifyListeners();
  }

  void _applyCustomerInfo(CustomerInfo info) {
    final hasEntitlement =
        info.entitlements.active.containsKey(_revenueCatEntitlementId);
    upgradeTo(hasEntitlement ? SubscriptionTier.plus : SubscriptionTier.free);
  }
}

enum SubscriptionTier { free, plus, lifetime }

enum SkinCategory { common, rare, epic, legendary, artist, secret }

extension on SkinCategory {
  String get label {
    switch (this) {
      case SkinCategory.common:
        return 'COMMON';
      case SkinCategory.rare:
        return 'RARE';
      case SkinCategory.legendary:
        return 'LEGENDARY';
      case SkinCategory.epic:
        return 'EPIC';
      case SkinCategory.artist:
        return 'ARTIST';
      case SkinCategory.secret:
        return 'SECRET';
    }
  }
}

enum CompassLetterRendering { flat, glossy, outline, neon }

class CompassSkin {
  const CompassSkin({
    required this.id,
    required this.name,
    required this.category,
    required this.isPremium,
    required this.backgroundColor,
    this.backgroundGradient,
    this.backgroundAsset,
    this.backgroundOverlay,
    this.backgroundScale = 1.0,
    this.backgroundShadows = const [],
    required this.letterColor,
    this.letterGradient,
    this.rendering = CompassLetterRendering.flat,
    this.textShadows = const [],
    this.letterSpacing = 2,
    this.letterStrokeWidth = 2,
    this.letterStrokeColor = Colors.white,
    this.textureOpacity = 0,
    this.animationDuration = const Duration(milliseconds: 700),
    this.animationCurve = Curves.easeOutCubic,
    this.letterScale = 1.0,
    this.prefersLightContent = false,
    this.enableInnerHighlight = false,
    this.innerHighlightColor = Colors.white,
    this.innerHighlightOpacity = 0.3,
    this.degreeColor,
  });

  final String id;
  final String name;
  final SkinCategory category;
  final bool isPremium;
  final Color backgroundColor;
  final Gradient? backgroundGradient;
  final String? backgroundAsset;
  final Color? backgroundOverlay;
  final double backgroundScale;
  final List<BoxShadow> backgroundShadows;
  final Color letterColor;
  final Gradient? letterGradient;
  final CompassLetterRendering rendering;
  final List<Shadow> textShadows;
  final double letterSpacing;
  final double letterStrokeWidth;
  final Color letterStrokeColor;
  final double textureOpacity;
  final Duration animationDuration;
  final Curve animationCurve;
  final double letterScale;
  final bool prefersLightContent;
  final bool enableInnerHighlight;
  final Color innerHighlightColor;
  final double innerHighlightOpacity;
  final Color? degreeColor;
}

final List<CompassSkin> kCompassSkins = [
  CompassSkin(
    id: 'depth',
    name: 'Minimalist Dark',
    category: SkinCategory.common,
    isPremium: true,
    backgroundColor: const Color(0xFF080808),
    backgroundGradient: const LinearGradient(
      colors: [Color(0xFF050505), Color(0xFF151515)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    letterColor: const Color(0xFFEFEFEF),
    textShadows: [
      Shadow(
        color: Colors.black,
        blurRadius: 30,
        offset: const Offset(0, 28),
      ),
    ],
    letterSpacing: 7,
    textureOpacity: 0.15,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.18,
  ),
  CompassSkin(
    id: 'minimalist-light',
    name: 'Minimalist Light',
    category: SkinCategory.common,
    isPremium: true,
    backgroundColor: Colors.white,
    letterColor: Colors.black.withOpacity(0.75),
    prefersLightContent: true,
    letterSpacing: 2,
    textureOpacity: 0,
    enableInnerHighlight: true,
    innerHighlightColor: Colors.white,
    innerHighlightOpacity: 0.6,
  ),
  CompassSkin(
    id: 'graphite',
    name: 'Graphite',
    category: SkinCategory.epic,
    isPremium: true,
    backgroundColor: const Color(0xFF0E1115),
    backgroundGradient: const RadialGradient(
      colors: [Color(0xFF171E27), Color(0xFF0E1115)],
      radius: 1.1,
    ),
    backgroundAsset: null,
    backgroundScale: 1.0,
    backgroundShadows: [
      BoxShadow(
        color: Colors.black.withOpacity(0.5),
        blurRadius: 40,
        offset: const Offset(0, 30),
      ),
    ],
    letterColor: const Color(0xFFE7DFD0),
    textShadows: [
      Shadow(
        color: Colors.black.withOpacity(0.8),
        offset: const Offset(0, 16),
        blurRadius: 24,
      ),
      Shadow(
        color: Colors.black.withOpacity(0.45),
        offset: const Offset(0, 4),
        blurRadius: 6,
      ),
    ],
    letterSpacing: 4,
    textureOpacity: 0.2,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.25,
  ),
  CompassSkin(
    id: 'crimson',
    name: 'Crimson',
    category: SkinCategory.rare,
    isPremium: true,
    backgroundColor: const Color(0xFF71080C),
    backgroundGradient: const LinearGradient(
      colors: [
        Color(0xFF8E1C21), // top-right accent
        Color(0xFF560606), // top-left deep tone
        Color(0xFF5C080B), // bottom-right tone
        Color(0xFF681116), // bottom-left shade
        Color(0xFF71080C), // center warmth
      ],
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
    ),
    letterColor: const Color(0xFFD3C6AD),
    degreeColor: const Color(0xFFD3C6AD),
    textShadows: [
      Shadow(
        color: Colors.black.withOpacity(0.5),
        blurRadius: 14,
        offset: const Offset(0, 9),
      ),
    ],
    letterSpacing: 3,
    textureOpacity: 0.08,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.22,
  ),
  CompassSkin(
    id: 'indigo',
    name: 'Indigo',
    category: SkinCategory.rare,
    isPremium: true,
    backgroundColor: const Color(0xFF181838),
    backgroundGradient: const LinearGradient(
      colors: [
        Color(0xFF181838),
        Color(0xFF2A2A52),
        Color(0xFF36386D),
      ],
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
    ),
    letterColor: const Color(0xFFD6CFCA),
    degreeColor: const Color(0xFFD6CFCA),
    textShadows: [
      Shadow(
        color: Colors.black.withOpacity(0.5),
        blurRadius: 12,
        offset: const Offset(0, 8),
      ),
    ],
    letterSpacing: 3,
    textureOpacity: 0.04,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.18,
  ),
  CompassSkin(
    id: 'slate',
    name: 'Slate',
    category: SkinCategory.epic,
    isPremium: true,
    backgroundColor: const Color(0xFF0B0F14),
    backgroundAsset: 'assets/backgrounds/Slate_BG.jpg',
    backgroundOverlay: null,
    backgroundScale: 1.0,
    backgroundShadows: [
      BoxShadow(
        color: Colors.black.withOpacity(0.45),
        blurRadius: 36,
        offset: const Offset(0, 28),
      ),
    ],
    letterColor: const Color(0xFFA7A195),
    textShadows: [
      Shadow(
        color: Colors.black.withOpacity(0.65),
        blurRadius: 14,
        offset: const Offset(0, 10),
      ),
    ],
    letterSpacing: 3,
    textureOpacity: 0.0,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.2,
  ),
  CompassSkin(
    id: 'pearl',
    name: 'Pearl',
    category: SkinCategory.epic,
    isPremium: true,
    backgroundColor: const Color(0xFFF5F0E7),
    backgroundGradient: const LinearGradient(
      colors: [Color(0xFFF5F0E7), Color(0xFFF6EFE6)],
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
    ),
    backgroundAsset: null,
    backgroundOverlay: null,
    letterColor: const Color(0xFFEAC978),
    degreeColor: const Color(0xFF524F34),
    textShadows: [
      Shadow(
        color: Colors.black.withOpacity(0.08),
        blurRadius: 8,
        offset: const Offset(0, 4),
      ),
    ],
    letterSpacing: 3,
    textureOpacity: 0.0,
    prefersLightContent: true,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.18,
  ),
  CompassSkin(
    id: 'carbon',
    name: 'Carbon',
    category: SkinCategory.legendary,
    isPremium: true,
    backgroundColor: const Color(0xFF0C0C0C),
    backgroundAsset: 'assets/backgrounds/Carbon.jpg',
    backgroundScale: 1.0,
    letterColor: const Color(0xFF737267),
    degreeColor: const Color(0xFF737267),
    textShadows: [
      Shadow(
        color: Colors.black.withOpacity(0.55),
        blurRadius: 14,
        offset: const Offset(0, 8),
      ),
    ],
    letterSpacing: 3,
    textureOpacity: 0.0,
    prefersLightContent: false,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.18,
  ),
  CompassSkin(
    id: 'ice-glass',
    name: 'Ice Glass',
    category: SkinCategory.rare,
    isPremium: true,
    backgroundColor: const Color(0xFFF5FAFD),
    backgroundGradient: const RadialGradient(
      center: Alignment.center,
      radius: 1.4,
      colors: [
        Color(0xFFF5FAFD), // center
        Color(0xFFF5F8FB),
        Color(0xFFEDF2F6),
        Color(0xFFF4F6FA),
        Color(0xFFF6F7FC),
      ],
      stops: [0.0, 0.35, 0.55, 0.75, 1.0],
    ),
    letterColor: const Color(0xFF86ACC8),
    degreeColor: const Color(0xFF86ACC8),
    textShadows: [
      Shadow(
        color: const Color(0xFF86ACC8).withOpacity(0.35),
        blurRadius: 18,
        offset: const Offset(0, 12),
      ),
    ],
    letterSpacing: 3,
    rendering: CompassLetterRendering.flat,
    textureOpacity: 0.0,
    prefersLightContent: true,
    enableInnerHighlight: true,
    innerHighlightColor: Colors.white,
    innerHighlightOpacity: 0.12,
  ),
];

const List<String> _cardinalDirections = ['N', 'E', 'S', 'W'];

String directionLabelFromDegrees(double degrees) {
  final normalized = degrees % 360;
  const labels = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  final index = ((normalized + 22.5) / 45).floor() % labels.length;
  return labels[index];
}
