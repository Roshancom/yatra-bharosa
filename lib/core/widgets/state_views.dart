import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../error/app_failure.dart';
import '../error/error_mapper.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'primary_button.dart';

/// Standard loading indicator.
class LoadingStateView extends StatelessWidget {
  const LoadingStateView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.teal),
            if (message != null) ...[
              const SizedBox(height: 12),
              Text(message!, style: AppTheme.body, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}

/// Standard error state showing an [AppFailure.userMessage] and optional retry.
class ErrorStateView extends StatelessWidget {
  const ErrorStateView({super.key, required this.failure, this.onRetry});

  final AppFailure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.red,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              failure.userMessage,
              style: AppTheme.bodyPrimary,
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Try again',
                variant: PrimaryButtonVariant.outlinedNavy,
                onPressed: onRetry,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Standard empty state for lists with no items.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
  });

  final String title;
  final String? message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.avatarMuted, size: 40),
            const SizedBox(height: 12),
            Text(
              title,
              style: AppTheme.bodyPrimary,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, style: AppTheme.body, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}

/// Renders an [AsyncValue] with the standard loading and error views.
///
/// Every screen backed by an async provider should use this (or the same
/// views) so loading and error handling look and behave consistently.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({
    super.key,
    required this.value,
    required this.data,
    this.onRetry,
    this.loadingMessage,
  });

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final String? loadingMessage;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: data,
      loading: () => LoadingStateView(message: loadingMessage),
      error: (error, _) =>
          ErrorStateView(failure: ErrorMapper.map(error), onRetry: onRetry),
    );
  }
}
