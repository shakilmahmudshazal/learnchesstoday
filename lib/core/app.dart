import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/catalog/catalog_screen.dart';
import '../features/trainer/trainer_screen.dart';

const accent = Color(0xFF2FA572);

class ChessProApp extends StatefulWidget {
  const ChessProApp({super.key});

  @override
  State<ChessProApp> createState() => _ChessProAppState();
}

class _ChessProAppState extends State<ChessProApp> {
  final _router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const CatalogScreen(),
        routes: [
          GoRoute(
            path: 'course/:id',
            builder: (_, state) =>
                TrainerScreen(courseId: state.pathParameters['id']!),
          ),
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
      colorScheme: ColorScheme.fromSeed(
        seedColor: accent,
        brightness: Brightness.dark,
      ),
    ),
    routerConfig: _router,
  );
}
