import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/account/account_screen.dart';
import '../features/account/privacy_screen.dart';
import '../features/catalog/catalog_screen.dart';
import '../features/community/community_screen.dart';
import '../features/creator/creator_screen.dart';
import '../features/games/games_screen.dart';
import '../features/leaderboard/leaderboard_screen.dart';
import '../features/review/review_screen.dart';
import '../features/trainer/trainer_screen.dart';
import 'board_colors.dart';
import 'providers.dart';

const accent = Color(0xFF2FA572);

class ChessProApp extends ConsumerStatefulWidget {
  const ChessProApp({super.key});

  @override
  ConsumerState<ChessProApp> createState() => _ChessProAppState();
}

class _ChessProAppState extends ConsumerState<ChessProApp> {
  final _router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const CatalogScreen(),
        routes: [
          GoRoute(
            path: 'course/:id',
            builder: (_, state) => TrainerScreen(
              key: ValueKey(state.pathParameters['id']),
              courseId: state.pathParameters['id']!,
            ),
          ),
          GoRoute(path: 'games', builder: (_, _) => const GamesScreen()),
          GoRoute(path: 'review', builder: (_, _) => const ReviewScreen()),
          GoRoute(path: 'create', builder: (_, _) => const CreatorScreen()),
          GoRoute(
            path: 'community',
            builder: (_, _) => const CommunityScreen(),
          ),
          GoRoute(
            path: 'leaderboard',
            builder: (_, _) => const LeaderboardScreen(),
          ),
          GoRoute(path: 'account', builder: (_, _) => const AccountScreen()),
          GoRoute(path: 'privacy', builder: (_, _) => const PrivacyScreen()),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Learn Chess Today',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      extensions: [BoardColors(ref.watch(boardStyleProvider))],
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.dark,
      ),
    ),
    routerConfig: _router,
  );
}
