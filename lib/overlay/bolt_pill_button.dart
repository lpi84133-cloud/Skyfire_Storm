import 'package:flutter/material.dart';

/// Shared button styling for the shell (gray) screens. Distinct from the
/// native game's controls: a golden-bronze pill with a subtle press-scale.
class BoltPillButton extends StatefulWidget {
  const BoltPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;

  @override
  State<BoltPillButton> createState() => _BoltPillButtonState();
}

class _BoltPillButtonState extends State<BoltPillButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(
            horizontal: 28,
            vertical: widget.compact ? 12 : 17,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFFF6C445), Color(0xFFB8801E)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFFFE28A),
              width: 2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF5A3A0F).withValues(alpha: 0.65),
                offset: const Offset(0, 5),
                blurRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                offset: const Offset(0, 4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Center(
            child: Text(
              widget.label,
              style: TextStyle(
                color: const Color(0xFF2A1B05),
                fontSize: widget.compact ? 16 : 19,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                shadows: const <Shadow>[
                  Shadow(
                    color: Color(0x55FFF3C6),
                    offset: Offset(0, 1),
                    blurRadius: 0,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Secondary action button (used for "Skip") — same pill shape, size and
/// colour as [BoltPillButton] so the two buttons look visually equal.
class MutedTextButton extends StatefulWidget {
  const MutedTextButton({
    super.key,
    required this.label,
    required this.onTap,
    this.compact = false,
    this.width,
  });

  final String label;
  final VoidCallback onTap;
  final bool compact;
  final double? width;

  @override
  State<MutedTextButton> createState() => _MutedTextButtonState();
}

class _MutedTextButtonState extends State<MutedTextButton> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _scale = 0.95),
      onTapCancel: () => setState(() => _scale = 1.0),
      onTapUp: (_) {
        setState(() => _scale = 1.0);
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _scale,
        duration: const Duration(milliseconds: 90),
        child: Container(
          width: widget.width,
          padding: EdgeInsets.symmetric(
            horizontal: 28,
            vertical: widget.compact ? 12 : 17,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFFF6C445), Color(0xFFB8801E)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFFFE28A),
              width: 2,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF5A3A0F).withValues(alpha: 0.65),
                offset: const Offset(0, 5),
                blurRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                offset: const Offset(0, 4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Center(
            child: Text(
              widget.label,
              style: TextStyle(
                color: const Color(0xFF2A1B05),
                fontSize: widget.compact ? 16 : 19,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                shadows: const <Shadow>[
                  Shadow(
                    color: Color(0x55FFF3C6),
                    offset: Offset(0, 1),
                    blurRadius: 0,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
