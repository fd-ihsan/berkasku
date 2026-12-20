import 'dart:math';

import 'package:flutter/material.dart';

/// Aturan gerak aplikasi:
/// 1. Easing: ease-out untuk semua gerakan masuk
/// 2. Stagger: 50 ms per item
/// 3. Press: mengecil ke 0.96 lalu memantul kembali (spring)
/// 4. Durasi: 200-300 ms
/// 5. Origin: transisi berasal dari tombol/kartu yang ditekan
const Duration kMotionFast = Duration(milliseconds: 220);
const Duration kMotionSlow = Duration(milliseconds: 300);
const int kStaggerMs = 50;
const Curve kEaseOut = Curves.easeOutCubic;

/// Efek tekan: mengecil saat disentuh, memantul saat dilepas.
/// Tidak mengganggu onTap anak (memakai Listener, bukan gesture).
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = 0.96});

  final Widget child;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  Offset? _start;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (e) {
        _start = e.position;
        _set(true);
      },
      onPointerMove: (e) {
        final s = _start;
        // Jari menggeser (scroll): lepaskan efek tekan.
        if (s != null && (e.position - s).distance > 12) _set(false);
      },
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: _down ? const Duration(milliseconds: 90) : kMotionFast,
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Muncul bertahap: fade + geser sedikit dari bawah, tunda 50 ms per urutan.
/// Hanya diputar sekali (state dipertahankan saat di-scroll).
class StaggerIn extends StatefulWidget {
  const StaggerIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<StaggerIn> createState() => _StaggerInState();
}

class _StaggerInState extends State<StaggerIn>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: kEaseOut);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(
      Duration(milliseconds: kStaggerMs * min(widget.index, 10)),
      () {
        if (mounted) _c.forward();
      },
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FadeTransition(
      opacity: _a,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(_a),
        child: widget.child,
      ),
    );
  }
}
