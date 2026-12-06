import 'package:flutter/material.dart';

import 'achievements_screen.dart';
import '../widgets/crystal.dart';
import 'profile_screen.dart';
import 'ranking_screen.dart';
import 'shop_screen.dart';
import 'topics_screen.dart';

/// Estrutura principal: cinco abas (trilha, ranking, conquistas, loja e perfil) com barra de navegação inferior.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _titles = [
    'QuizOrtografia',
    'Ranking da semana',
    'Conquistas',
    'Loja',
    'Perfil',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        centerTitle: false,
        actions: const [WalletBar()],
      ),
      // Cada aba é recriada ao ser aberta, então sempre mostra dados atuais.
      body: switch (_index) {
        0 => const TopicsScreen(),
        1 => const RankingScreen(),
        2 => const AchievementsScreen(),
        3 => const ShopScreen(),
        _ => const ProfileScreen(),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Trilha',
          ),
          NavigationDestination(
            icon: Icon(Icons.leaderboard_outlined),
            selectedIcon: Icon(Icons.leaderboard),
            label: 'Ranking',
          ),
          NavigationDestination(
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: 'Conquistas',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'Loja',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
