import 'package:material_ui/material_ui.dart';

import '../theme/app_motion.dart';

/// Memunculkan [child] sekali dengan memudar sambil naik sedikit.
///
/// Beri [index] berurutan agar beberapa bagian masuk bergantian.
class Reveal extends StatefulWidget {
  final Widget child;
  final int index;
  final double offset;

  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 18,
  });

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  // Bagian bawah daftar panjang tidak boleh menunggu terlalu lama.
  static const _maxSteps = 8;

  late final AnimationController _controller;
  late final Animation<double> _animation;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final delay = AppMotion.stagger * widget.index.clamp(0, _maxSteps);
    final total = delay + AppMotion.slow;
    _controller = AnimationController(vsync: this, duration: total);
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: AppMotion.enter,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _animation,
    alwaysIncludeSemantics: true,
    child: AnimatedBuilder(
      animation: _animation,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, (1 - _animation.value) * widget.offset),
        child: child,
      ),
      child: widget.child,
    ),
  );
}

/// Membungkus setiap anak dengan [Reveal] secara berurutan. [SizedBox] sebagai
/// jarak dilewati agar urutannya tetap rapat.
List<Widget> revealAll(List<Widget> children, {int from = 0}) {
  var index = from;
  return [
    for (final child in children)
      child is SizedBox && child.child == null
          ? child
          : Reveal(
              // GlobalKey hanya boleh dipakai satu widget.
              key: child.key is GlobalKey ? null : child.key,
              index: index++,
              child: child,
            ),
  ];
}

/// Memutar ulang gerak masuk setiap kali [active] berubah menjadi benar,
/// misalnya saat tab dipilih. Isi dan statusnya tidak dibuat ulang.
class RevealOnActivate extends StatefulWidget {
  final bool active;
  final Widget child;

  const RevealOnActivate({
    super.key,
    required this.active,
    required this.child,
  });

  @override
  State<RevealOnActivate> createState() => _RevealOnActivateState();
}

class _RevealOnActivateState extends State<RevealOnActivate>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.medium,
    value: 1,
  );

  @override
  void didUpdateWidget(covariant RevealOnActivate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active && !AppMotion.reduced(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, child) {
      // Tidak digeser: header halaman harus tetap menempel pada app bar.
      final value = AppMotion.enter.transform(_controller.value);
      return Opacity(opacity: 0.5 + 0.5 * value, child: child);
    },
    child: widget.child,
  );
}

/// Angka bulat yang menghitung naik dari nilai sebelumnya.
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle? style;

  const CountUp(this.value, {super.key, this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
    tween: IntTween(begin: 0, end: value),
    duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.draw,
    curve: AppMotion.enter,
    builder: (context, current, _) =>
        Text('$current', semanticsLabel: '$value', style: style),
  );
}
