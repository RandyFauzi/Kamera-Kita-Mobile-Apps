import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'capture_theme.dart';
import 'clear_glass.dart';

class GlassNavDestination {
  const GlassNavDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class GlassBottomNavBar extends StatefulWidget {
  const GlassBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<GlassNavDestination> destinations;

  @override
  State<GlassBottomNavBar> createState() => _GlassBottomNavBarState();
}

class _GlassBottomNavBarState extends State<GlassBottomNavBar>
    with SingleTickerProviderStateMixin {
  static const double _itemWidth = 136;
  static const double _barPadding = 6;

  late final AnimationController _controller;
  late Animation<double> _animation;
  late double _position;
  bool _isDragging = false;
  bool _isPressed = false;
  int? _lastHapticIndex;

  @override
  void initState() {
    super.initState();
    _position = widget.selectedIndex.toDouble();
    _lastHapticIndex = widget.selectedIndex;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(() {
        setState(() {
          _position = _animation.value;
        });
      });
    _animation = AlwaysStoppedAnimation(_position);
  }

  @override
  void didUpdateWidget(covariant GlassBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isDragging && oldWidget.selectedIndex != widget.selectedIndex) {
      _animateTo(widget.selectedIndex.toDouble());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    _animation = Tween<double>(begin: _position, end: target).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _controller.forward(from: 0);
  }

  void _handleDragStart(DragStartDetails details) {
    _controller.stop();
    setState(() => _isDragging = true);
    _updateDragPosition(details.localPosition.dx);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _updateDragPosition(details.localPosition.dx);
  }

  void _updateDragPosition(double localX) {
    final maxIdx = (widget.destinations.length - 1).toDouble();
    final raw = ((localX - _barPadding - (_itemWidth / 2)) / _itemWidth).clamp(
      0.0,
      maxIdx,
    );
    final nearest = raw.round();
    if (nearest != _lastHapticIndex) {
      _lastHapticIndex = nearest;
      HapticFeedback.selectionClick();
    }
    setState(() => _position = raw);
  }

  void _handleDragEnd(DragEndDetails details) {
    final target = _position.round().clamp(0, widget.destinations.length - 1);
    setState(() {
      _isDragging = false;
      _isPressed = false;
    });
    _animateTo(target.toDouble());
    if (target != widget.selectedIndex) {
      widget.onDestinationSelected(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.destinations.length;
    final innerWidth = _itemWidth * count;
    final activeEffect = _isDragging || _isPressed;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: _handleDragUpdate,
          onHorizontalDragEnd: _handleDragEnd,
          onHorizontalDragCancel: () {
            setState(() {
              _isDragging = false;
              _isPressed = false;
            });
            _animateTo(widget.selectedIndex.toDouble());
          },
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFEFF4F9),
                  Color(0xFFFDFEFF),
                  Color(0xFFE6EEF6),
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.96),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: brandDeepBlue.withValues(alpha: 0.12),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
                BoxShadow(
                  color: brandInk.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(_barPadding),
              child: SizedBox(
                width: innerWidth,
                height: 58,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Active 3D Liquid Glass Cushion Pill
                    Positioned(
                      left: _position * _itemWidth,
                      top: activeEffect ? -3 : 0,
                      bottom: activeEffect ? -3 : 0,
                      width: _itemWidth,
                      child: IgnorePointer(
                        child: AnimatedScale(
                          scale: activeEffect ? 1.07 : 1.0,
                          duration: const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          child: activeEffect
                              ? ClearGlassSurface(
                                  borderRadius: 999,
                                  blur: 2.5,
                                  tint: const Color(0xFF7DD3FC),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.white.withValues(alpha: 0.88),
                                          const Color(0xFFBAE6FD)
                                              .withValues(alpha: 0.72),
                                        ],
                                      ),
                                    ),
                                  ),
                                )
                              : DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(999),
                                    gradient: const LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Color(0xFFFFFFFF),
                                        Color(0xFFF0F9FF),
                                        Color(0xFFBAE6FD),
                                      ],
                                      stops: [0.0, 0.55, 1.0],
                                    ),
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF38BDF8)
                                            .withValues(alpha: 0.34),
                                        blurRadius: 18,
                                        offset: const Offset(0, 5),
                                      ),
                                      BoxShadow(
                                        color: brandDeepBlue.withValues(
                                          alpha: 0.08,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                    ),
                    // Tab items (razor-sharp above the pill)
                    Row(
                      children: [
                        for (final (index, item) in widget.destinations.indexed)
                          _GlassNavItem(
                            width: _itemWidth,
                            item: item,
                            closeness: (1.0 - (index - _position).abs()).clamp(
                              0.0,
                              1.0,
                            ),
                            selected: index == widget.selectedIndex,
                            onTap: () {
                              if (index != widget.selectedIndex) {
                                HapticFeedback.selectionClick();
                              }
                              _animateTo(index.toDouble());
                              widget.onDestinationSelected(index);
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassNavItem extends StatelessWidget {
  const _GlassNavItem({
    required this.width,
    required this.item,
    required this.closeness,
    required this.selected,
    required this.onTap,
  });

  final double width;
  final GlassNavDestination item;
  final double closeness;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(const Color(0xFF475569), brandInk, closeness)!;
    final iconColor = Color.lerp(const Color(0xFF0284C7), brandInk, closeness)!;
    final scale = lerpDouble(1.0, 1.05, closeness)!;
    final active = closeness > 0.5;

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        splashColor: brandBlue.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: SizedBox(
          width: width,
          height: 58,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Transform.scale(
                scale: scale,
                child: Icon(
                  active ? item.activeIcon : item.icon,
                  size: 22,
                  color: iconColor,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.15,
                  color: color,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
