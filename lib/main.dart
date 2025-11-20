import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:provider/provider.dart';

const _displayFontFamily = '.SF Pro Display';
const _textFontFamily = '.SF Pro Text';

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

void main() {
  runApp(const CompassApp());
}

class CompassApp extends StatelessWidget {
  const CompassApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CompassSettings(),
      child: MaterialApp(
        title: '(fun) Compass',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: _textFontFamily,
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.indigo,
            brightness: Brightness.dark,
          ),
          textTheme: Typography().white.apply(
            fontFamily: _textFontFamily,
            bodyColor: Colors.white,
            displayColor: Colors.white,
          ),
        ),
        home: const CompassHomePage(),
      ),
    );
  }
}

class CompassHomePage extends StatefulWidget {
  const CompassHomePage({super.key});

  @override
  State<CompassHomePage> createState() => _CompassHomePageState();
}

class _CompassHomePageState extends State<CompassHomePage> {
  StreamSubscription<CompassEvent>? _headingSubscription;
  Timer? _fallbackTimer;
  double? _heading;
  double _simulatedHeading = 12;
  String _direction = '--';
  String? _lastDirection;

  @override
  void initState() {
    super.initState();
    _listenForHeading();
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
      await _triggerFeedback(nextDirection);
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
    super.dispose();
  }

  Future<void> _openSettingsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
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
    final skin = settings.activeSkin;
    final textColor = skin.prefersLightContent ? Colors.black87 : Colors.white;

    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: skin.backgroundColor,
          gradient: skin.backgroundGradient,
          boxShadow: skin.backgroundShadows,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (skin.backgroundAsset != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage(skin.backgroundAsset!),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            if (skin.textureOpacity > 0)
              SkinTextureOverlay(opacity: skin.textureOpacity),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    child: Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '(fun) Compass',
                              style: _bodyTextStyle(
                                fontSize: 20,
                                color: textColor,
                              ),
                            ),
                            Text(
                              'Typographic navigation',
                              style: _bodyTextStyle(
                                fontWeight: FontWeight.w500,
                                fontSize: 12,
                                letterSpacing: 2,
                                color: textColor.withOpacity(0.7),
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
                  Expanded(
                    child: Center(
                      child: CompassReadout(
                        direction: _direction,
                        degrees: settings.showDegrees ? _heading : null,
                        skin: skin,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: ActiveSkinBadge(
                      skin: skin,
                      locked: skin.isPremium && !settings.hasPremiumAccess,
                      onTap: () {
                        _openSettingsSheet();
                      },
                      onGalleryTap: _openSkinGallery,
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
    final baseSize = shortest * 0.38 * skin.letterScale;
    final degreeSize = baseSize * 0.18;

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
          ),
        ),
        if (degrees != null) const SizedBox(height: 8),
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
  });

  final String label;
  final CompassSkin skin;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final style = _displayTextStyle(
      fontSize: fontSize,
      letterSpacing: skin.letterSpacing,
      shadows: skin.textShadows,
      color: skin.letterGradient == null ? skin.letterColor : Colors.white,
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

    if (skin.enableInnerHighlight && skin.innerHighlightOpacity > 0) {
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

    return layeredText;
  }
}

class PremiumDegreeLabel extends StatelessWidget {
  const PremiumDegreeLabel({
    super.key,
    required this.degrees,
    required this.skin,
    required this.fontSize,
  });

  final double degrees;
  final CompassSkin skin;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      '${degrees.round()}°',
      style: _bodyTextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w500,
        letterSpacing: 4,
        color: skin.prefersLightContent
            ? Colors.black.withOpacity(0.7)
            : Colors.white70,
        shadows: [
          Shadow(
            color: Colors.black.withOpacity(0.45),
            offset: const Offset(0, 4),
            blurRadius: 8,
          ),
          Shadow(
            color: Colors.black.withOpacity(0.2),
            offset: const Offset(0, 10),
            blurRadius: 18,
          ),
        ],
      ),
    );
  }
}

class ActiveSkinBadge extends StatelessWidget {
  const ActiveSkinBadge({
    super.key,
    required this.skin,
    required this.locked,
    required this.onTap,
    required this.onGalleryTap,
  });

  final CompassSkin skin;
  final bool locked;
  final VoidCallback onTap;
  final VoidCallback onGalleryTap;

  @override
  Widget build(BuildContext context) {
    final textColor = skin.prefersLightContent ? Colors.black87 : Colors.white;
    final background = skin.prefersLightContent
        ? Colors.white.withOpacity(0.65)
        : Colors.black.withOpacity(0.35);
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: textColor.withOpacity(0.3),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    gradient: skin.backgroundGradient,
                    color: skin.backgroundColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      skin.name,
                      style: _bodyTextStyle(
                        fontSize: 16,
                        color: textColor,
                      ),
                    ),
                    Text(
                      skin.category.label,
                      style: _bodyTextStyle(
                        fontWeight: FontWeight.w500,
                        letterSpacing: 2,
                        fontSize: 11,
                        color: textColor.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Icon(
                  locked ? Icons.lock_outline_rounded : Icons.palette_outlined,
                  color: textColor,
                ),
              ],
            ),
          ),
        ),
        TextButton(
          onPressed: onGalleryTap,
          child: Text(
            'View skins',
            style: _bodyTextStyle(
              letterSpacing: 2,
              color: textColor,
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
    final previewSkins =
        settings.skins.length > 4 ? settings.skins.take(4).toList() : settings.skins;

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
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                children: [
                  SectionHeader(title: 'Skins Gallery'),
                  GridView.builder(
                    itemCount: previewSkins.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.9,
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
                          settings.selectSkin(skin);
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SkinsGalleryPage(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.grid_view_rounded),
                    label: const Text('See all skins'),
                  ),
                  const SizedBox(height: 32),
                  SectionHeader(title: 'Behavior'),
                  ToggleTile(
                    title: 'Sound',
                    subtitle: 'Soft magnetic tick on changes',
                    value: settings.soundEnabled,
                    onChanged: settings.toggleSound,
                  ),
                  ToggleTile(
                    title: 'Haptics',
                    subtitle: 'Subtle taps + pops on cardinal points',
                    value: settings.hapticsEnabled,
                    onChanged: settings.toggleHaptics,
                  ),
                  ToggleTile(
                    title: 'Degrees',
                    subtitle: 'Tiny numeric readout under the letters',
                    value: settings.showDegrees,
                    onChanged: settings.toggleDegrees,
                  ),
                  const SizedBox(height: 32),
                  SectionHeader(title: 'SUPER!FUN Compass+'),
                  CompassSubscriptionCard(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SubscriptionPage(),
                        ),
                      );
                    },
                    hasPremium: settings.hasPremiumAccess,
                  ),
                  const SizedBox(height: 32),
                  SectionHeader(title: 'Widgets & Support'),
                  WidgetPreviewTile(
                    onConfigure: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Widgets coming soon!'),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  SupportRow(
                    onSupport: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Support: hello@funcompass.app'),
                        ),
                      );
                    },
                    onRate: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Opening App Store listing...'),
                        ),
                      );
                    },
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
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: skin.backgroundGradient,
          color: skin.backgroundColor,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: borderColor, width: selected ? 2 : 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 16,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              skin.name,
              style: _bodyTextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontSize: 14,
              ),
            ),
            const Spacer(),
            Align(
              alignment: Alignment.center,
              child: Text(
                'NE',
                style: _displayTextStyle(
                  color: skin.prefersLightContent
                      ? Colors.black.withOpacity(0.8)
                      : Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  letterSpacing: skin.letterSpacing,
                  shadows: skin.textShadows,
                ),
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Text(
                  skin.category.label,
                  style: _bodyTextStyle(
                    color: Colors.white.withOpacity(0.7),
                    letterSpacing: 2,
                    fontSize: 10,
                  ),
                ),
                const Spacer(),
                if (locked) const Icon(Icons.lock_outline, size: 16),
                if (!locked && selected)
                  const Icon(Icons.check_rounded, size: 18),
              ],
            ),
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
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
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

class CompassSubscriptionCard extends StatelessWidget {
  const CompassSubscriptionCard({
    super.key,
    required this.onTap,
    required this.hasPremium,
  });

  final VoidCallback onTap;
  final bool hasPremium;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF2E335A), Color(0xFF1C1B33)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withOpacity(0.15)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Compass+',
              style: _bodyTextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            Text(
              hasPremium ? 'All perks active' : 'Unlock every skin & gesture',
              style: _bodyTextStyle(fontWeight: FontWeight.w500, color: Colors.white70),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: const [
                FeatureChip(label: 'All skins'),
                FeatureChip(label: 'Custom haptics'),
                FeatureChip(label: 'Premium motion'),
                FeatureChip(label: 'Zero ads'),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onTap,
              child: Text(hasPremium ? 'Manage plan' : 'Upgrade'),
            ),
          ],
        ),
      ),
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
  const WidgetPreviewTile({super.key, required this.onConfigure});

  final VoidCallback onConfigure;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                'NW',
                style: _displayTextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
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
          TextButton(
            onPressed: onConfigure,
            child: const Text('Configure'),
          ),
        ],
      ),
    );
  }
}

class SupportRow extends StatelessWidget {
  const SupportRow({
    super.key,
    required this.onSupport,
    required this.onRate,
  });

  final VoidCallback onSupport;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onSupport,
            icon: const Icon(Icons.chat_bubble_outline),
            label: Text(
              'Support',
              style: _bodyTextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onRate,
            icon: const Icon(Icons.star_border_rounded),
            label: Text(
              'Rate app',
              style: _bodyTextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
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
            onTap: () => settings.selectSkin(skin),
          );
        },
      ),
    );
  }
}

class SubscriptionPage extends StatelessWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<CompassSettings>();
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF090812), Color(0xFF1B1D3B)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'SUPER!FUN Compass+',
                style: _bodyTextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'All skins, cinematic transitions, custom haptics, and absolutely no ads.',
                style: _bodyTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 32),
              PlanCard(
                label: 'Annual',
                price: '\$9.99 / year',
                description: 'Best value. Includes a 3-day trial.',
                highlighted: true,
                onTap: () {
                  settings.upgradeTo(SubscriptionTier.plus);
                  Navigator.of(context).pop();
                },
              ),
              PlanCard(
                label: 'Monthly',
                price: '\$0.99 / month',
                description: 'Flexible access to every skin.',
                onTap: () {
                  settings.upgradeTo(SubscriptionTier.plus);
                  Navigator.of(context).pop();
                },
              ),
              PlanCard(
                label: 'Lifetime',
                price: '\$18.99 one-time',
                description: 'Own the whole experience forever.',
                onTap: () {
                  settings.upgradeTo(SubscriptionTier.lifetime);
                  Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: 24),
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Purchases restored.'),
                    ),
                  );
                },
                child: const Text('Restore purchases'),
              ),
              const SizedBox(height: 12),
              Text(
                'Free tier keeps a basic skin, degrees, and friendly animations. Upgrade anytime from settings.',
                style: _bodyTextStyle(color: Colors.white60, fontWeight: FontWeight.w500),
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
    required this.label,
    required this.price,
    required this.description,
    required this.onTap,
    this.highlighted = false,
  });

  final String label;
  final String price;
  final String description;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: _bodyTextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              price,
              style: _bodyTextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: _bodyTextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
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
  final List<CompassSkin> _skins = List.unmodifiable(kCompassSkins);

  CompassSkin _activeSkin = kCompassSkins.first;
  bool _soundEnabled = true;
  bool _hapticsEnabled = true;
  bool _showDegrees = true;
  SubscriptionTier _tier = SubscriptionTier.free;

  List<CompassSkin> get skins => _skins;
  CompassSkin get activeSkin => _activeSkin;
  bool get soundEnabled => _soundEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get showDegrees => _showDegrees;
  SubscriptionTier get tier => _tier;
  bool get hasPremiumAccess =>
      _tier == SubscriptionTier.plus || _tier == SubscriptionTier.lifetime;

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

  void upgradeTo(SubscriptionTier tier) {
    _tier = tier;
    notifyListeners();
  }
}

enum SubscriptionTier { free, plus, lifetime }

enum SkinCategory { common, rare, legendary, artist, secret }

extension on SkinCategory {
  String get label {
    switch (this) {
      case SkinCategory.common:
        return 'COMMON';
      case SkinCategory.rare:
        return 'RARE';
      case SkinCategory.legendary:
        return 'LEGENDARY';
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
  });

  final String id;
  final String name;
  final SkinCategory category;
  final bool isPremium;
  final Color backgroundColor;
  final Gradient? backgroundGradient;
  final String? backgroundAsset;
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
}

final List<CompassSkin> kCompassSkins = [
  CompassSkin(
    id: 'graphite',
    name: 'Graphite',
    category: SkinCategory.common,
    isPremium: false,
    backgroundColor: const Color(0xFF0D1015),
    backgroundGradient: const LinearGradient(
      colors: [Color(0xFF0D1015), Color(0xFF1E232D)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    backgroundAsset: 'assets/backgrounds/Graphite_texture.png',
    backgroundShadows: [
      BoxShadow(
        color: Colors.black.withOpacity(0.5),
        blurRadius: 40,
        offset: const Offset(0, 30),
      ),
    ],
    letterColor: const Color(0xFFEAE7DC),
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
    id: 'opal',
    name: 'Opal',
    category: SkinCategory.rare,
    isPremium: true,
    backgroundColor: const Color(0xFFF7F2EB),
    backgroundGradient: const LinearGradient(
      colors: [Color(0xFFFDFCFB), Color(0xFFE2D1C3)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    letterColor: const Color(0xFFFCFCFC),
    letterGradient: const LinearGradient(
      colors: [Color(0xFFFFFFFF), Color(0xFFCFC9BF)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    textShadows: [
      Shadow(
        color: Colors.black26,
        blurRadius: 8,
        offset: Offset.zero,
      ),
    ],
    letterSpacing: 3,
    rendering: CompassLetterRendering.glossy,
    textureOpacity: 0.12,
    prefersLightContent: true,
    enableInnerHighlight: true,
    innerHighlightOpacity: 0.4,
  ),
  CompassSkin(
    id: 'chroma',
    name: 'Chroma',
    category: SkinCategory.legendary,
    isPremium: true,
    backgroundColor: const Color(0xFF090A2C),
    backgroundGradient: const LinearGradient(
      colors: [Color(0xFF090A2C), Color(0xFF2E1460)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    letterColor: Colors.white,
    letterGradient: const LinearGradient(
      colors: [Color(0xFF00F5A0), Color(0xFF00D9F5), Color(0xFFFFA8A8)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    textShadows: [
      Shadow(
        color: Colors.deepPurple,
        blurRadius: 20,
      ),
    ],
    letterSpacing: 5,
    rendering: CompassLetterRendering.neon,
    textureOpacity: 0.08,
    enableInnerHighlight: true,
    innerHighlightColor: Colors.cyanAccent,
    innerHighlightOpacity: 0.35,
  ),
  CompassSkin(
    id: 'wireframe',
    name: 'Wireframe',
    category: SkinCategory.artist,
    isPremium: true,
    backgroundColor: const Color(0xFF040404),
    backgroundGradient: const LinearGradient(
      colors: [Color(0xFF01060A), Color(0xFF0A1A22)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ),
    letterColor: const Color(0xFF4EF2FF),
    rendering: CompassLetterRendering.outline,
    textShadows: [
      Shadow(
        color: Colors.cyanAccent,
        blurRadius: 16,
      ),
    ],
    letterSpacing: 6,
    letterStrokeColor: const Color(0xFF59FFC4),
    letterStrokeWidth: 3,
    textureOpacity: 0.05,
    enableInnerHighlight: false,
  ),
  CompassSkin(
    id: 'gold-karat',
    name: 'Gold Karat',
    category: SkinCategory.legendary,
    isPremium: true,
    backgroundColor: const Color(0xFF2F1A00),
    backgroundGradient: const LinearGradient(
      colors: [Color(0xFF2F1A00), Color(0xFF4A2C07)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    letterColor: const Color(0xFFFFE2A0),
    letterGradient: const LinearGradient(
      colors: [Color(0xFFFFE9B9), Color(0xFFC99946)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ),
    textShadows: [
      Shadow(
        color: Colors.black.withOpacity(0.8),
        blurRadius: 18,
        offset: const Offset(0, 10),
      ),
      Shadow(
        color: Colors.black.withOpacity(0.4),
        blurRadius: 32,
        offset: const Offset(0, 28),
      ),
    ],
    letterSpacing: 3,
    textureOpacity: 0.1,
    enableInnerHighlight: true,
    innerHighlightColor: Colors.white,
    innerHighlightOpacity: 0.5,
  ),
  CompassSkin(
    id: 'depth',
    name: 'Depth',
    category: SkinCategory.secret,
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
    id: 'mono',
    name: 'Minimalist B&W',
    category: SkinCategory.common,
    isPremium: false,
    backgroundColor: Colors.white,
    letterColor: Colors.black,
    prefersLightContent: true,
    letterSpacing: 2,
    textureOpacity: 0,
    enableInnerHighlight: true,
    innerHighlightColor: Colors.white,
    innerHighlightOpacity: 0.6,
  ),
];

const List<String> _cardinalDirections = ['N', 'E', 'S', 'W'];

String directionLabelFromDegrees(double degrees) {
  final normalized = degrees % 360;
  const labels = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
  final index = ((normalized + 22.5) / 45).floor() % labels.length;
  return labels[index];
}
