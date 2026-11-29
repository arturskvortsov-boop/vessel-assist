import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../palette_state.dart';
import '../router.dart';
import '../theme.dart';

/// Глобальная кнопка быстрого доступа (FAB) с "лучами солнца".
///
/// Доступна на любом экране (подключается в MaterialApp.router.builder).
///
/// Анимация:
///  - закрыто: кнопка ⚡ стоит справа внизу;
///  - при нажатии: кнопка плавно смещается в центр (вниз экрана),
///    и из неё веером "выпрыгивают" кнопки-лучи:
///    HOME, SEARCH, AI, PORT DISTANCE, BRIDGE, ENGINE.
class GlobalQuickFab extends StatefulWidget {
  const GlobalQuickFab({super.key});

  @override
  State<GlobalQuickFab> createState() => _GlobalQuickFabState();
}

class _GlobalQuickFabState extends State<GlobalQuickFab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _open = false;

  static const double _mainSize = 60;
  static const double _raySize = 50;
  static const double _radius = 130;

  // Отступы в закрытом состоянии (справа внизу).
  static const double _closedRight = 16;
  static const double _closedBottom = 84;
  // Отступ снизу в открытом состоянии (по центру).
  static const double _openBottom = 40;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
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
    Future.delayed(const Duration(milliseconds: 160), () {
      if (!mounted) return;
      // GlobalQuickFab живёт в MaterialApp.builder (выше Router),
      // поэтому context.push/go не находит GoRouter. Используем appRouter напрямую.
      if (replace) {
        appRouter.go(route);
      } else {
        appRouter.push(route);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = PaletteState.palette;
    final accent = palette.accent;
    final gold = palette.secondary;

    final actions = <_QuickAction>[
      _QuickAction(
        icon: Icons.home_outlined,
        label: 'HOME',
        color: accent,
        onTap: () => _go('/', replace: true),
      ),
      _QuickAction(
        icon: Icons.search,
        label: 'SEARCH',
        color: accent,
        onTap: () => _go('/search'),
      ),
      _QuickAction(
        icon: Icons.auto_awesome_outlined,
        label: 'AI',
        color: gold,
        onTap: () => _go('/assistant'),
      ),
      _QuickAction(
        icon: Icons.straighten,
        label: 'PORT DISTANCE',
        color: accent,
        onTap: () => _go('/deck/port_distance'),
      ),
      _QuickAction(
        icon: Icons.explore_outlined,
        label: 'BRIDGE',
        color: accent,
        onTap: () => _go('/deck'),
      ),
      _QuickAction(
        icon: Icons.settings_outlined,
        label: 'ENGINE',
        color: gold,
        onTap: () => _go('/engine'),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenW = constraints.maxWidth;
        final screenH = constraints.maxHeight;

        // Центр основной кнопки в открытом состоянии (по центру внизу).
        final openCenterX = screenW / 2;
        final openCenterY = screenH - _openBottom - _mainSize / 2;

        // Центр основной кнопки в закрытом состоянии (справа внизу).
        final closedCenterX = screenW - _closedRight - _mainSize / 2;
        final closedCenterY = screenH - _closedBottom - _mainSize / 2;

        return FocusScope(
          skipTraversal: true,
          canRequestFocus: false,
          child: ExcludeFocus(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Лучи — рисуем только когда открыто (или в процессе анимации).
                if (_open || _controller.isAnimating)
                  for (int i = 0; i < actions.length; i++)
                    _buildRay(
                      actions[i],
                      i,
                      actions.length,
                      openCenterX,
                      openCenterY,
                    ),
                // Основная кнопка — плавно перемещается из угла в центр.
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutCubic,
                  left: _open
                      ? openCenterX - _mainSize / 2
                      : closedCenterX - _mainSize / 2,
                  top: _open
                      ? openCenterY - _mainSize / 2
                      : closedCenterY - _mainSize / 2,
                  child: _buildMainButton(accent, gold),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Угол луча: веер над кнопкой — от 180° (влево) до 360° (вправо),
  /// т.е. полукруг вверх. i=0 -> левый, последний -> правый.
  double _angleFor(int index, int total) {
    const startDeg = 180.0; // влево
    const endDeg = 360.0; // вправо
    if (total <= 1) return 270.0 * math.pi / 180;
    final t = index / (total - 1);
    final deg = startDeg + (endDeg - startDeg) * t;
    return deg * math.pi / 180;
  }

  Widget _buildRay(
    _QuickAction action,
    int index,
    int total,
    double centerX,
    double centerY,
  ) {
    final delay = index * 0.05;
    final anim = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.clamp(0.0, 0.6),
        (delay + 0.5).clamp(0.0, 1.0),
        curve: Curves.easeOutBack,
      ),
    );

    final angle = _angleFor(index, total);
    final dx = math.cos(angle) * _radius;
    final dy = math.sin(angle) * _radius;

    // Целевая позиция центра луча.
    final targetX = centerX + dx;
    final targetY = centerY + dy;

    return Positioned(
      left: targetX - _raySize / 2,
      top: targetY - _raySize / 2,
      child: AnimatedBuilder(
        animation: anim,
        builder: (context, child) {
          final v = anim.value.clamp(0.0, 1.0);
          // Вылет из центра кнопки к целевой позиции.
          final offsetX = -dx * (1 - v);
          final offsetY = -dy * (1 - v);
          return IgnorePointer(
            ignoring: !_open,
            child: Opacity(
              opacity: v,
              child: Transform.translate(
                offset: Offset(offsetX, offsetY),
                child: Transform.scale(
                  scale: 0.5 + 0.5 * v,
                  child: child,
                ),
              ),
            ),
          );
        },
        child: _buildRayButton(action),
      ),
    );
  }

  Widget _buildRayButton(_QuickAction action) {
    // Без Tooltip: GlobalQuickFab живёт в MaterialApp.builder (вне Overlay),
    // а Tooltip требует Overlay -> "No Overlay widget found".
    return Material(
      color: cardSolid,
      shape: CircleBorder(side: BorderSide(color: action.color)),
      elevation: 4,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: action.onTap,
        child: SizedBox(
          width: _raySize,
          height: _raySize,
          child: Icon(action.icon, color: action.color, size: 24),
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
            width: _mainSize,
            height: _mainSize,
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
