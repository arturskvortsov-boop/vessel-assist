import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../palette_state.dart';
import '../theme.dart';

/// Глобальная кнопка быстрого доступа (FAB) с "лучами".
///
/// Доступна на любом экране (подключается в MaterialApp.router.builder).
/// При нажатии из неё "вылетают" кнопки быстрого перехода:
/// ДОМОЙ, ПОИСК, ИИ, Дистанция, Мостик, Машина.
class GlobalQuickFab extends StatefulWidget {
  const GlobalQuickFab({super.key});

  @override
  State<GlobalQuickFab> createState() => _GlobalQuickFabState();
}

class _GlobalQuickFabState extends State<GlobalQuickFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _open = !_open);
    if (_open) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _go(String route, {bool replace = false}) {
    _toggle();
    // Небольшая задержка, чтобы анимация закрытия началась до навигации.
    Future.delayed(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      if (replace) {
        context.go(route);
      } else {
        context.push(route);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = PaletteState.palette;
    final accent = palette.accent;
    final gold = palette.secondary;

    // Список "лучей": иконка, подпись, маршрут, цвет, replace.
    final actions = <_QuickAction>[
      _QuickAction(
        icon: Icons.home_outlined,
        label: 'ДОМОЙ',
        color: accent,
        onTap: () => _go('/', replace: true),
      ),
      _QuickAction(
        icon: Icons.search,
        label: 'ПОИСК',
        color: accent,
        onTap: () => _go('/search'),
      ),
      _QuickAction(
        icon: Icons.auto_awesome_outlined,
        label: 'ИИ',
        color: gold,
        onTap: () => _go('/assistant'),
      ),
      _QuickAction(
        icon: Icons.straighten,
        label: 'ДИСТАНЦИЯ',
        color: accent,
        onTap: () => _go('/deck/port_distance'),
      ),
      _QuickAction(
        icon: Icons.explore_outlined,
        label: 'МОСТИК',
        color: accent,
        onTap: () => _go('/deck'),
      ),
      _QuickAction(
        icon: Icons.settings_outlined,
        label: 'МАШИНА',
        color: gold,
        onTap: () => _go('/engine'),
      ),
    ];

    return Stack(
      alignment: Alignment.bottomRight,
      children: [
        // Затемнение фона при открытом меню (тап закрывает).
        if (_open)
          Positioned.fill(
            child: GestureDetector(
              onTap: _toggle,
              child: Container(color: Colors.black.withValues(alpha: 0.35)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(right: 16, bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // "Лучи" — вылетают снизу вверх с поочерёдной анимацией.
              for (int i = 0; i < actions.length; i++)
                _buildRay(actions[i], i, actions.length),
              const SizedBox(height: 12),
              // Основная кнопка.
              _buildMainButton(accent, gold),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRay(_QuickAction action, int index, int total) {
    // Поочерёдное появление: снизу (последний) -> вверх (первый).
    final delay = (total - 1 - index) * 0.08;
    final anim = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.clamp(0.0, 0.6),
        (delay + 0.4).clamp(0.0, 1.0),
        curve: Curves.easeOutBack,
      ),
    );

    return SizeTransition(
      sizeFactor: anim,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: anim,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Подпись.
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: cardSolid,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: border),
                ),
                child: Text(
                  action.label,
                  style: TextStyle(
                    color: text,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              // Кнопка-луч.
              Material(
                color: cardSolid,
                shape: CircleBorder(side: BorderSide(color: action.color)),
                elevation: 4,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: action.onTap,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(action.icon, color: action.color, size: 22),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainButton(Color accent, Color gold) {
    return AnimatedRotation(
      turns: _open ? 0.125 : 0.0, // поворот на 45° при открытии
      duration: const Duration(milliseconds: 260),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        elevation: 8,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: _toggle,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [accent, gold],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(
              _open ? Icons.close : Icons.bolt,
              color: Colors.white,
              size: 28,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}
