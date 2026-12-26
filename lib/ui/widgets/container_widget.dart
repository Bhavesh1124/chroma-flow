import 'package:flutter/material.dart';

import '../../core/models/container_bin.dart';
import '../../services/theme_manager.dart';

class ContainerRowWidget extends StatelessWidget {
  final List<ContainerBin> containers;
  final AppThemeData theme;
  final bool colorBlindSymbols;
  final String? pulseContainerId;

  const ContainerRowWidget({
    super.key,
    required this.containers,
    required this.theme,
    this.colorBlindSymbols = false,
    this.pulseContainerId,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: containers.map((bin) {
        final col = theme.colorFor(bin.color);
        final isPulse = bin.id == pulseContainerId && bin.isFull;
        return AnimatedScale(
          scale: isPulse ? 1.06 : 1.0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.elasticOut,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: theme.containerGlass,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: bin.isLocked
                    ? theme.secondaryText.withValues(alpha: 0.45)
                    : bin.isFull
                        ? col
                        : col.withValues(alpha: 0.55),
                width: bin.isFull ? 2.4 : 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: bin.isFull
                      ? col.withValues(alpha: 0.25)
                      : Colors.black.withValues(alpha: 0.05),
                  blurRadius: bin.isFull ? 10 : 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (bin.isLocked)
                      Icon(Icons.lock_rounded, size: 13, color: theme.secondaryText)
                    else if (bin.isFull)
                      Icon(Icons.check_circle_rounded, size: 14, color: col)
                    else
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: col,
                          shape: BoxShape.circle,
                        ),
                      ),
                    const SizedBox(width: 5),
                    Text(
                      colorBlindSymbols
                          ? '${ThemeManager.glyphLabel(bin.color)} ${bin.filledBalls.length}/${bin.capacity}'
                          : '${bin.filledBalls.length}/${bin.capacity}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: bin.isLocked ? theme.secondaryText : theme.primaryText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(bin.capacity, (i) {
                    final filled = i < bin.filledBalls.length;
                    final slotColor = filled
                        ? theme.colorFor(bin.filledBalls[i])
                        : theme.trackBase;
                    return Container(
                      width: 14,
                      height: 14,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: slotColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: filled
                              ? Colors.white.withValues(alpha: 0.5)
                              : theme.trackRail,
                          width: 1.2,
                        ),
                      ),
                    );
                  }),
                ),
                if (bin.isLocked) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Need ${bin.lockedByColor!.label}',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: theme.secondaryText,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
