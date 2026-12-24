import 'dart:math' as math;

import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;
import 'package:package_info_plus/package_info_plus.dart';

/// Recolours the logo for navy: navy strokes become white, the gold `Go` and
/// road dashes stay gold (the same filter as the customer app's splash).
const ColorFilter _kOnNavyLogoFilter = ColorFilter.matrix(<double>[
  1.0, 0.0, 2.4, 0.0, 0.0,
  0.0, 1.0, 2.1, 0.0, 0.0,
  0.0, 0.0, 2.5, 0.0, 0.0,
  0.0, 0.0, 0.0, 1.0, 0.0,
]);

/// Branded launch screen shown while the captain app initialises, the same
/// design as the customer app's splash with a "captain" label under the logo.
///
/// Sized from the shortest screen side so it keeps its proportions on every
/// phone, and ignores the system font scale (it is a brand mark).
class BeepGoSplash extends StatefulWidget {
  final bool isRtl;
  const BeepGoSplash({super.key, required this.isRtl});

  @override
  State<BeepGoSplash> createState() => _BeepGoSplashState();
}

class _BeepGoSplashState extends State<BeepGoSplash>
    with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end) => CurvedAnimation(
        parent: _intro,
        curve: Interval(begin, end, curve: Curves.easeOutCubic),
      );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final unit = math.min(size.shortestSide, 520.0);
    final tagSize = (unit * 0.04).clamp(13.0, 18.0);

    final mark = _interval(0.0, 0.6);
    final tag = _interval(0.45, 1.0);

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Directionality(
        textDirection: widget.isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.25),
              radius: 1.15,
              colors: [
                AppTheme.beepgoDarkNavy,
                Color(0xFF061B40),
                Color(0xFF030D22),
              ],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
          child: SizedBox.expand(
            child: SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 5),

                  // ── Logo ─────────────────────────────────────
                  FadeTransition(
                    opacity: mark,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.88, end: 1).animate(mark),
                      child: ColorFiltered(
                        colorFilter: _kOnNavyLogoFilter,
                        child: Image.asset(
                          'assets/images/beepgo_logo.png',
                          width: unit * 0.8,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),

                  // ── Captain label ────────────────────────────
                  FadeTransition(
                    opacity: tag,
                    child: _CaptainLabel(
                      text: widget.isRtl ? 'كابتن' : 'CAPTAIN',
                      unit: unit,
                    ),
                  ),
                  SizedBox(height: unit * 0.03),

                  // ── Tagline ──────────────────────────────────
                  FadeTransition(
                    opacity: tag,
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: unit * 0.1),
                      child: Text(
                        widget.isRtl
                            ? 'رحلاتك ومحطاتك في مكان واحد'
                            : 'Your trips and stops in one place',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(
                          color: Colors.white.withValues(alpha: 0.72),
                          fontSize: tagSize,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),

                  const Spacer(flex: 6),

                  // ── Loading bar ──────────────────────────────
                  FadeTransition(
                    opacity: tag,
                    child: _LoadingBar(
                      animation: _loop,
                      width: unit * 0.22,
                    ),
                  ),

                  SizedBox(height: unit * 0.06),

                  // ── Version (from the installed package) ─────
                  FadeTransition(
                    opacity: tag,
                    child: FutureBuilder<PackageInfo>(
                      future: _packageInfo,
                      builder: (context, snapshot) {
                        final label = snapshot.hasData
                            ? ThisApplicationViewModel.formatAppVersionInfo(snapshot.data!)
                            : '';
                        return Text(
                          label.isEmpty ? ' ' : 'v$label',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.35),
                            fontSize: 11,
                            letterSpacing: 0.6,
                          ),
                        );
                      },
                    ),
                  ),

                  SizedBox(height: unit * 0.05),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Gold label between two thin gold lines.
class _CaptainLabel extends StatelessWidget {
  final String text;
  final double unit;
  const _CaptainLabel({required this.text, required this.unit});

  @override
  Widget build(BuildContext context) {
    final line = Container(
      width: unit * 0.12,
      height: 1.5,
      color: AppTheme.beepgoAccentYellow.withValues(alpha: 0.8),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        line,
        Padding(
          padding: EdgeInsets.symmetric(horizontal: unit * 0.035),
          child: Text(
            text,
            style: GoogleFonts.cairo(
              color: AppTheme.beepgoAccentYellow,
              fontSize: (unit * 0.045).clamp(14.0, 20.0),
              fontWeight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
        ),
        line,
      ],
    );
  }
}

/// Thin track with a gold segment sliding across it.
class _LoadingBar extends StatelessWidget {
  final Animation<double> animation;
  final double width;
  const _LoadingBar({required this.animation, required this.width});

  @override
  Widget build(BuildContext context) {
    final segment = width * 0.38;
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: Container(
        width: width,
        height: 3,
        color: Colors.white.withValues(alpha: 0.12),
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(animation.value);
            return Stack(
              children: [
                Positioned(
                  left: -segment + (width + segment) * t,
                  top: 0,
                  bottom: 0,
                  width: segment,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.beepgoAccentYellow,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
