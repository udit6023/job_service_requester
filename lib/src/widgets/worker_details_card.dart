import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ApiModels/job_person.dart';
import '../ui/requester_style.dart';

/// A small card for the worker on the job: amber avatar with initials,
/// [caption] (e.g. "Your porter"), name, [subtitle] (or their phone or
/// email), and Call / Email buttons for what the worker has. Shows nothing
/// when [worker] is null.
class WorkerDetailsCard extends StatelessWidget {
  const WorkerDetailsCard({
    super.key,
    required this.worker,
    this.caption,
    this.subtitle,
  });

  final JobPerson? worker;
  final String? caption;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final w = worker;
    if (w == null) return const SizedBox.shrink();
    final name = w.displayName ?? 'Your porter';
    final line = subtitle ?? w.mobile ?? w.email;
    return Semantics(
      container: true,
      label: '${caption ?? 'Porter'} $name',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: RequesterColors.background, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: RequesterColors.amber,
              child: Text(
                w.initials,
                style: const TextStyle(color: RequesterColors.ink, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (caption != null)
                    Text(caption!, style: const TextStyle(fontSize: 12, color: RequesterColors.muted)),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: RequesterColors.ink),
                  ),
                  if (line != null)
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: RequesterColors.muted),
                    ),
                ],
              ),
            ),
            if (w.mobile != null) _contact(context, Icons.call, 'Call $name', Uri(scheme: 'tel', path: w.mobile)),
            if (w.email != null)
              _contact(context, Icons.mail_outline, 'Email $name', Uri(scheme: 'mailto', path: w.email)),
          ],
        ),
      ),
    );
  }

  Widget _contact(BuildContext context, IconData icon, String tooltip, Uri uri) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon),
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          backgroundColor: RequesterColors.surface,
          foregroundColor: RequesterColors.ink,
        ),
        onPressed: () async {
          final opened = await launchUrl(uri).catchError((_) => false);
          if (!opened && context.mounted) {
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              SnackBar(content: Text('No app to open ${uri.path}')),
            );
          }
        },
      ),
    );
  }
}
