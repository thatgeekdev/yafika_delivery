import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// A round profile photo with the initials as a fallback (no photo, still
/// loading, or the picture could not be fetched).
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.avatarUrl,
    this.radius = 30,
  });

  final String name;
  final String? avatarUrl;
  final double radius;

  /// "Maria Joaquina" -> "MJ"; one name -> its first letter.
  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();

    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.gold,
      child: Text(
        initials(name),
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          color: AppColors.wineDark,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.7,
        ),
      ),
    );

    final url = avatarUrl;
    if (url == null || url.isEmpty) return fallback;

    final size = radius * 2;

    return ClipOval(
      child: Image.network(
        url,
        key: const Key('user-avatar-image'),
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 2).round(),
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size, child: fallback),
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : SizedBox(width: size, height: size, child: fallback),
      ),
    );
  }
}
