import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Seamlessly blends the TigerBay emblem into dark obsidian backgrounds by
/// feathering the PNG's square edges via a radial alpha mask and placing a
/// soft, diffused crimson-gold ambient halo behind it.
class TigerBayEmblem extends StatelessWidget {
  final double size;
  final IconData fallbackIcon;
  final Color fallbackColor;

  const TigerBayEmblem({
    super.key,
    this.size = 38,
    this.fallbackIcon = CupertinoIcons.sparkles,
    this.fallbackColor = const Color(0xFFD4AF37),
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Softly diffused crimson + gold nebula behind the tiger crest
          Positioned(
            width: size * 1.65,
            height: size * 1.65,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFE2231A).withValues(alpha: 0.34),
                      const Color(0xFFD4AF37).withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.48, 1.0],
                  ),
                ),
              ),
            ),
          ),
          // Feather the opaque square PNG edges so no square boundary ever shows
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect bounds) => const RadialGradient(
              colors: [
                Colors.white,
                Colors.white,
                Colors.transparent,
              ],
              stops: [0.0, 0.56, 0.96],
            ).createShader(bounds),
            child: Image.asset(
              'assets/images/tigerbay_logo.png',
              width: size,
              height: size,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Icon(
                fallbackIcon,
                size: size * 0.5,
                color: fallbackColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
