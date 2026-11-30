import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../auth/models/user_model.dart';

/// Displays a user's profile photo (local preview or remote URL) with an
/// accessible initials fallback matching the `DESIGN.md` color palette.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.user,
    required this.appConfig,
    this.size = 44,
    this.previewBytes,
  });

  final UserModel user;
  final AppConfig appConfig;
  final double size;
  final Uint8List? previewBytes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final resolvedUrl = appConfig.resolveMediaUrl(user.profilePhotoUrl);

    Widget content;
    if (previewBytes != null) {
      content = Image.memory(
        previewBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _InitialsFallback(
          initials: user.initials,
          size: size,
          colorScheme: colorScheme,
          textTheme: theme.textTheme,
        ),
      );
    } else if (resolvedUrl != null) {
      content = Image.network(
        resolvedUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _InitialsFallback(
          initials: user.initials,
          size: size,
          colorScheme: colorScheme,
          textTheme: theme.textTheme,
        ),
      );
    } else {
      content = _InitialsFallback(
        initials: user.initials,
        size: size,
        colorScheme: colorScheme,
        textTheme: theme.textTheme,
      );
    }

    return Semantics(
      label: 'Avatar ${user.name}',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: colorScheme.outline),
        ),
        child: ClipOval(child: content),
      ),
    );
  }
}

class _InitialsFallback extends StatelessWidget {
  const _InitialsFallback({
    required this.initials,
    required this.size,
    required this.colorScheme,
    required this.textTheme,
  });

  final String initials;
  final double size;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: colorScheme.primary,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: textTheme.titleMedium?.copyWith(
          color: colorScheme.onPrimary,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
