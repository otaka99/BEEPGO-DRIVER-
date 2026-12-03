import 'package:flutter/material.dart';
import 'bg_tokens.dart';

/// Driver avatar: renders network image when available, or a navy circle with the
/// first letter of [name] (never a plain black circle).
class BgAvatar extends StatelessWidget {
  final String? avatarUrl;
  final String? name;
  final double size;

  const BgAvatar({
    super.key,
    this.avatarUrl,
    this.name,
    this.size = 44,
  });

  String _initial() {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'B';
    return trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl?.trim();
    final hasUrl = url != null && url.isNotEmpty;

    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(
            color: BgColors.navy,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            _initial(),
            style: TextStyle(
              fontFamily: BgText.fontFamily,
              fontSize: size * 0.42,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        );

    if (!hasUrl) return fallback();

    return ClipOval(
      child: Container(
        width: size,
        height: size,
        color: BgColors.navy,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return fallback();
          },
          errorBuilder: (_, __, ___) => fallback(),
        ),
      ),
    );
  }
}
