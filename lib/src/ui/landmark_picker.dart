import 'package:flutter/material.dart';

import '../ApiModels/landmark.dart';
import 'requester_style.dart';

/// A searchable list of the venue's places. Pops with the chosen
/// [Landmarks].
class LandmarkPicker extends StatefulWidget {
  const LandmarkPicker({
    super.key,
    required this.landmarks,
    required this.title,
    required this.delivery,
  });

  final List<Landmarks> landmarks;
  final String title;

  /// Draws the D badge instead of P.
  final bool delivery;

  @override
  State<LandmarkPicker> createState() => _LandmarkPickerState();
}

class _LandmarkPickerState extends State<LandmarkPicker> {
  final _search = TextEditingController();
  late List<Landmarks> _shown = _named;

  List<Landmarks> get _named =>
      widget.landmarks.where((l) => (l.name ?? '').trim().isNotEmpty).toList()
        ..sort((a, b) => a.name!.toLowerCase().compareTo(b.name!.toLowerCase()));

  void _filter(String text) {
    final q = text.trim().toLowerCase();
    setState(() {
      _shown = q.isEmpty
          ? _named
          : _named.where((l) {
              return l.name!.toLowerCase().contains(q) ||
                  (l.buildingName?.toLowerCase().contains(q) ?? false) ||
                  floorLabel(l.floor).toLowerCase().contains(q);
            }).toList();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: RequesterColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _search,
              autofocus: true,
              onChanged: _filter,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search places',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          Expanded(
            child: _shown.isEmpty
                ? const Center(child: Text('No places match', style: bodyMuted))
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: _shown.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, indent: 72, color: RequesterColors.divider),
                    itemBuilder: (context, i) {
                      final l = _shown[i];
                      final details = landmarkDetails(l);
                      return ListTile(
                        minTileHeight: 64,
                        leading: PlaceBadge(delivery: widget.delivery),
                        title: Text(l.name!, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: details.isEmpty ? null : Text(details),
                        onTap: () => Navigator.pop(context, l),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
