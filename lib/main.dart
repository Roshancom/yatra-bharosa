import 'dart:async';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'data/app_providers.dart';
import 'data/models.dart';

void main() {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();

      final errorMessage = ValueNotifier<String?>(null);

      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        final msg = details.exceptionAsString();
        if (!_isBenignFontNetworkError(msg)) {
          Future.microtask(() => errorMessage.value ??= msg);
        }
      };

      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        final msg = error.toString();
        if (_isBenignFontNetworkError(msg)) {
          return true;
        }
        Future.microtask(() => errorMessage.value ??= '$error');
        return true;
      };

      ErrorWidget.builder = (FlutterErrorDetails details) {
        return StartupErrorScreen(message: details.exceptionAsString());
      };

      runApp(
        ProviderScope(
          child: ValueListenableBuilder<String?>(
            valueListenable: errorMessage,
            builder: (context, error, _) {
              if (error != null) {
                return MaterialApp(
                  title: 'Yatra Bharosa',
                  debugShowCheckedModeBanner: false,
                  home: StartupErrorScreen(message: error),
                );
              }
              return const YatraBharosaApp();
            },
          ),
        ),
      );
    },
    (Object error, StackTrace stack) {
      if (_isBenignFontNetworkError(error.toString())) {
        return;
      }
      runApp(
        MaterialApp(
          title: 'Yatra Bharosa',
          debugShowCheckedModeBanner: false,
          home: StartupErrorScreen(message: '$error'),
        ),
      );
    },
  );
}

bool _isBenignFontNetworkError(String message) {
  return message.contains('fonts.gstatic.com') ||
      message.contains('google_fonts');
}

class YatraBharosaApp extends ConsumerWidget {
  const YatraBharosaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appModeProvider);
    final router = ref.watch(goRouterProvider);

    return MaterialApp.router(
      title: 'Yatra Bharosa',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildTheme(isAbhibhavak: mode == AppMode.abhibhavak),
      routerConfig: router,
    );
  }
}

/// Fallback error screen displayed if an unhandled error occurs during startup or rendering.
class StartupErrorScreen extends StatelessWidget {
  const StartupErrorScreen({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.red,
                  size: 48,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Something went wrong',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
