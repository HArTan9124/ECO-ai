class PostureSample {
  PostureSample({
    required this.posture,
    required this.trial,
    required this.frame,
    required this.timestamp,
    required this.sensors,
    this.remarks = '',
  });

  final String posture;
  final int trial;
  final String frame;
  final DateTime timestamp;
  final List<int> sensors;

  /// Free-text annotation entered by the researcher at recording time.
  final String remarks;
}