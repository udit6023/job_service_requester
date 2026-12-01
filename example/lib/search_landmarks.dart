
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:job_service_requester/job_service_requester.dart';

class LandmarkSearchScreen extends StatefulWidget {
  final List<Landmarks> landmarkList;
  final String title;

  const LandmarkSearchScreen({
    super.key,
    required this.landmarkList,
    required this.title,
  });

  @override
  State<LandmarkSearchScreen> createState() =>
      _LandmarkSearchScreenState();
}

class _LandmarkSearchScreenState
    extends State<LandmarkSearchScreen> {
  final TextEditingController searchController =
  TextEditingController();

  List<Landmarks> filteredLandmarks = [];

  @override
  void initState() {
    super.initState();
    filteredLandmarks = widget.landmarkList;
    searchController.addListener(_filterLandmarks);
  }

  void _filterLandmarks() {
    final query = searchController.text.trim().toLowerCase();

    setState(() {
      if (query.isEmpty) {
        filteredLandmarks = widget.landmarkList;
      } else {
        filteredLandmarks = widget.landmarkList.where((landmark) {
          final name = landmark.name?.toLowerCase() ?? '';
          final building =
              landmark.buildingName?.toLowerCase() ?? '';
          final venue = landmark.venueName?.toLowerCase() ?? '';
          final floor = landmark.floor?.toString() ?? '';

          return name.contains(query) ||
              building.contains(query) ||
              venue.contains(query) ||
              floor.contains(query);
        }).toList();
      }
    });
  }

  String _subtitle(Landmarks landmark) {
    return [
      if (landmark.floor != null)
        'Floor ${landmark.floor}',
      if (landmark.buildingName?.isNotEmpty == true)
        landmark.buildingName!,
      if (landmark.venueName?.isNotEmpty == true)
        landmark.venueName!,
    ].join(' • ');
  }

  @override
  void dispose() {
    searchController.removeListener(_filterLandmarks);
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'Search landmark...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: searchController.clear,
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          Expanded(
            child: filteredLandmarks.isEmpty
                ? const Center(
              child: Text('No landmarks found'),
            )
                : ListView.separated(
              itemCount: filteredLandmarks.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                color: Colors.grey.shade200,
              ),
              itemBuilder: (context, index) {
                final landmark = filteredLandmarks[index];

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFF1F1F1),
                    child: Icon(
                      Icons.location_on_outlined,
                      color: Colors.black87,
                    ),
                  ),
                  title: Text(
                    landmark.name ?? 'Unnamed Landmark',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    _subtitle(landmark).isEmpty
                        ? 'Building details unavailable'
                        : _subtitle(landmark),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.grey,
                  ),
                  onTap: () {
                    Navigator.pop(context, landmark);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
