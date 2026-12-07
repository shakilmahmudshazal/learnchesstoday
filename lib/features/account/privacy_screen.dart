import 'package:flutter/material.dart';

import '../../core/widgets.dart';

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  static const _sections = {
    'Without an account':
        'Your progress, streak and courses are stored only in this browser.',
    'With an account':
        'Signing in with Google or with email gives us your name and email '
        'address, held by Firebase Authentication, which also handles '
        'passwords. Your progress, XP and streak are stored '
        'in Google Cloud Firestore so they follow you between devices.',
    'Chess.com games':
        'If you enter a Chess.com username, your browser asks Chess.com for '
        'that player\'s public games. The games stay in this browser. When '
        'you are signed in, only the username is saved to your account. '
        'This site is not affiliated with Chess.com.',
    'What others can see':
        'Nothing, unless you choose to. Publishing a course shows the course '
        'and your first name or chosen public name. Joining the '
        'leaderboard shows your public name, XP and streak. Published '
        'courses carry an internal account identifier.',
    'Deleting':
        'The Account page deletes your account, progress, leaderboard entry '
        'and published courses.',
    'Engine analysis':
        'Stockfish runs inside your browser; your games are not sent anywhere '
        'for analysis. Stockfish and Stockfish.js are free software under '
        'the GNU GPL version 3. Source: github.com/nmrugg/stockfish.js and '
        'github.com/official-stockfish/Stockfish. This app\'s own source: '
        'github.com/shakilmahmudshazal/learnchesstoday.',
    'Credits':
        'Opening names and moves come from lichess-org/chess-openings, '
        'released into the public domain (CC0). Coach notes are drafts '
        'and have not been reviewed by a titled player.',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Privacy and credits')),
    body: PageList(
      children: [
        for (final e in _sections.entries) ...[
          Text(e.key, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(e.value),
          const SizedBox(height: 16),
        ],
      ],
    ),
  );
}
