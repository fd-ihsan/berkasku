import 'package:flutter/material.dart';

/// Papan angka PIN 6 digit ala aplikasi bank.
/// Ubah [resetToken] dari luar untuk mengosongkan isian.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.onComplete,
    this.subtitle,
    this.error,
    this.resetToken = 0,
    this.bottomLeft,
    this.enabled = true,
    this.header,
  });

  static const int length = 6;

  final String title;
  final String? subtitle;
  final String? error;
  final int resetToken;
  final ValueChanged<String> onComplete;
  final Widget? bottomLeft;
  final bool enabled;
  final Widget? header;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';

  @override
  void didUpdateWidget(covariant PinPad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resetToken != widget.resetToken) _pin = '';
  }

  void _add(String d) {
    if (!widget.enabled || _pin.length >= PinPad.length) return;
    setState(() => _pin += d);
    if (_pin.length == PinPad.length) {
      final value = _pin;
      Future.microtask(() => widget.onComplete(value));
    }
  }

  void _back() {
    if (!widget.enabled || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Widget _key(Widget child, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        width: 76,
        height: 76,
        child: InkResponse(
          onTap: onTap,
          radius: 38,
          child: Center(child: child),
        ),
      ),
    );
  }

  Widget _digit(String d) => _key(
        Text(d, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w500)),
        () => _add(d),
      );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            widget.header ?? Icon(Icons.lock_outline, size: 40, color: scheme.primary),
            const SizedBox(height: 16),
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            if (widget.subtitle != null) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  widget.subtitle!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < PinPad.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    margin: const EdgeInsets.symmetric(horizontal: 7),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length ? scheme.primary : Colors.transparent,
                      border: Border.all(color: scheme.primary, width: 1.5),
                    ),
                  ),
              ],
            ),
            SizedBox(
              height: 44,
              child: Center(
                child: widget.error == null
                    ? null
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          widget.error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.error),
                        ),
                      ),
              ),
            ),
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (final k in row) _digit(k)],
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: Center(child: widget.bottomLeft),
                  ),
                ),
                _digit('0'),
                _key(const Icon(Icons.backspace_outlined), _back),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
