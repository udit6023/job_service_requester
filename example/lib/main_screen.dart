
import 'package:example/search_landmarks.dart';
import 'package:flutter/material.dart';
import 'package:job_service_requester/job_service_requester.dart';

class RequestJobScreen extends StatefulWidget {
  final List<Landmarks> landmarkList;

  final Future<void> Function(
      Landmarks source,
      Landmarks destination,
      ) onRequestJob;

  const RequestJobScreen({
    super.key,
    required this.landmarkList,
    required this.onRequestJob,
  });

  @override
  State<RequestJobScreen> createState() => _RequestJobScreenState();
}

class _RequestJobScreenState extends State<RequestJobScreen> {
  Landmarks? selectedSource;
  Landmarks? selectedDestination;

  Future<void> _selectLandmark({required bool isSource}) async {
    final selected = await Navigator.push<Landmarks>(
      context,
      MaterialPageRoute(
        builder: (_) => LandmarkSearchScreen(
          landmarkList: widget.landmarkList,
          title: isSource ? 'Select Source' : 'Select Destination',
        ),
      ),
    );

    if (selected == null || !mounted) return;

    setState(() {
      if (isSource) {
        selectedSource = selected;
      } else {
        selectedDestination = selected;
      }
    });
  }

  Widget _buildLocationField({
    required String label,
    required String hint,
    required Landmarks? landmark,
    required VoidCallback onTap,
    required IconData icon,
    required Color iconColor,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    landmark?.name ?? hint,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: landmark == null
                          ? Colors.grey
                          : Colors.black,
                    ),
                  ),
                  if (landmark != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      _landmarkDetails(landmark),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(
              Icons.search,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  String _landmarkDetails(Landmarks landmark) {
    return [
      if (landmark.floor != null) 'Floor ${landmark.floor}',
      if (landmark.buildingName?.isNotEmpty == true)
        landmark.buildingName!,
      if (landmark.venueName?.isNotEmpty == true)
        landmark.venueName!,
    ].join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    final canRequest =
        selectedSource != null && selectedDestination != null;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F7),
      appBar: AppBar(
        title: const Text(
          'Request a Job',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Where do you need to go?',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Select your pickup and destination locations.',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 28),

            _buildLocationField(
              label: 'SOURCE',
              hint: 'Choose source location',
              landmark: selectedSource,
              onTap: () => _selectLandmark(isSource: true),
              icon: Icons.radio_button_checked,
              iconColor: Colors.green,
            ),

            Padding(
              padding: const EdgeInsets.only(left: 27),
              child: Container(
                height: 28,
                width: 2,
                color: Colors.grey.shade300,
              ),
            ),

            _buildLocationField(
              label: 'DESTINATION',
              hint: 'Choose destination location',
              landmark: selectedDestination,
              onTap: () => _selectLandmark(isSource: false),
              icon: Icons.location_on,
              iconColor: Colors.red,
            ),
            
            SizedBox(height: 100,),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: canRequest
                    ? () async {
                  await widget.onRequestJob(
                    selectedSource!,
                    selectedDestination!,
                  );
                }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black,
                  disabledBackgroundColor: Colors.grey.shade300,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Request Job',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
