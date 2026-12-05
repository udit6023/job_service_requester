import 'package:data_repository/data_repository.dart';
import 'package:flutter/material.dart';

import '../ApiModels/landmark.dart';

/// The requester app's colours: the same family as the worker app. Green
/// marks the pick-up, amber the delivery and the porter, ink the actions.
abstract final class RequesterColors {
  static const ink = Color(0xFF111614);
  static const background = Color(0xFFF3F4F1);
  static const surface = Color(0xFFFFFFFF);
  static const muted = Color(0xFF545D59);
  static const line = Color(0xFFDADDD8);
  static const border = Color(0xFFE3E5E0);
  static const divider = Color(0xFFEEF0EC);
  static const green = Color(0xFF0F7B50);
  static const amber = Color(0xFFFFB61E);
  static const amberDark = Color(0xFFE09A00);
  static const amberTint = Color(0xFFFFF1D2);
  static const red = Color(0xFFB3261E);
  static const mapBackground = Color(0xFFE8EAE6);
}

ThemeData requesterTheme() {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: RequesterColors.green,
      primary: RequesterColors.ink,
      onPrimary: Colors.white,
      surface: RequesterColors.surface,
      error: RequesterColors.red,
    ),
    scaffoldBackgroundColor: RequesterColors.background,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: RequesterColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: RequesterColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: RequesterColors.line),
      ),
    ),
  );
}

const headline = TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: RequesterColors.ink);
const bodyMuted = TextStyle(fontSize: 16, height: 1.5, color: RequesterColors.muted);

/// What each job type is called and drawn with.
extension JobTypeLook on JobType {
  String get label => wire;

  IconData get icon => switch (this) {
        JobType.patient => Icons.accessible,
        JobType.medicine => Icons.medication_outlined,
        JobType.document => Icons.description_outlined,
        JobType.equipment => Icons.inventory_2_outlined,
        JobType.cleaning => Icons.cleaning_services_outlined,
      };
}

/// "Ground floor", "Floor 2", ...
String floorLabel(int? floor) => floor == null ? '' : (floor == 0 ? 'Ground floor' : 'Floor $floor');

/// Floor and building of a landmark, e.g. "Floor 3 · Block A".
String landmarkDetails(Landmarks l) => [
      if (l.floor != null) floorLabel(l.floor),
      if (l.buildingName?.isNotEmpty == true) l.buildingName!,
    ].join(' · ');

/// The round "P" (pick-up, green) or "D" (delivery, amber) badge.
class PlaceBadge extends StatelessWidget {
  const PlaceBadge({super.key, required this.delivery, this.size = 32});

  final bool delivery;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: delivery ? RequesterColors.amber : RequesterColors.green,
          shape: BoxShape.circle,
        ),
        child: Text(
          delivery ? 'D' : 'P',
          style: TextStyle(
            color: delivery ? RequesterColors.ink : Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.42,
          ),
        ),
      );
}

/// A full-width pill button: filled ink, outlined, or plain text.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.style = PillStyle.filled,
    this.height = 64,
    this.busy = false,
    this.color = RequesterColors.ink,
  });

  final String label;
  final VoidCallback? onPressed;
  final PillStyle style;
  final double height;
  final bool busy;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fg = style == PillStyle.filled ? Colors.white : color;
    final child = busy
        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
        : Text(label);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(height / 2));
    final text = TextStyle(fontSize: height >= 60 ? 18 : 16, fontWeight: FontWeight.w700);
    final size = Size.fromHeight(height);
    final action = busy ? null : onPressed;
    return switch (style) {
      PillStyle.filled => FilledButton(
          onPressed: action,
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: fg,
            disabledBackgroundColor: color.withValues(alpha: busy ? 1 : 0.3),
            disabledForegroundColor: busy ? fg : Colors.white,
            minimumSize: size,
            shape: shape,
            textStyle: text,
          ),
          child: child,
        ),
      PillStyle.outlined => OutlinedButton(
          onPressed: action,
          style: OutlinedButton.styleFrom(
            foregroundColor: fg,
            side: BorderSide(color: color, width: 2),
            minimumSize: size,
            shape: shape,
            textStyle: text,
          ),
          child: child,
        ),
      PillStyle.text => TextButton(
          onPressed: action,
          style: TextButton.styleFrom(foregroundColor: fg, minimumSize: size, shape: shape, textStyle: text),
          child: child,
        ),
    };
  }
}

enum PillStyle { filled, outlined, text }

/// The job's type, id, pick-up and delivery, in a white card.
class JobSummaryCard extends StatelessWidget {
  const JobSummaryCard({
    super.key,
    required this.jobType,
    required this.source,
    required this.destination,
    this.jobId,
    this.flat = false,
  });

  final JobType jobType;
  final Landmarks source;
  final Landmarks destination;
  final String? jobId;

  /// Grey, borderless: inside a sheet.
  final bool flat;

  @override
  Widget build(BuildContext context) {
    Widget place(bool delivery, Landmarks l) => Row(
          children: [
            PlaceBadge(delivery: delivery, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.name ?? (delivery ? 'Delivery point' : 'Pick-up point'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
            if (l.floor != null)
              Text(floorLabel(l.floor), style: const TextStyle(fontSize: 13, color: RequesterColors.muted)),
          ],
        );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: flat ? RequesterColors.background : RequesterColors.surface,
        borderRadius: BorderRadius.circular(flat ? 16 : 20),
        border: flat ? null : Border.all(color: RequesterColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!flat) ...[
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: RequesterColors.ink, borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    jobType.label,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
                const Spacer(),
                if (jobId != null)
                  Text(
                    'Job ${jobId!.length > 6 ? jobId!.substring(jobId!.length - 6) : jobId}',
                    style: const TextStyle(fontSize: 12, color: RequesterColors.muted, fontFamily: 'monospace'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          place(false, source),
          const SizedBox(height: 12),
          place(true, destination),
        ],
      ),
    );
  }
}
