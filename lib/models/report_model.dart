import 'date_parsing.dart';

class ReportModel {
  final String id;
  final String videoId;
  final String reporterId;
  final String reason;
  final DateTime createdAt;

  const ReportModel({
    required this.id,
    required this.videoId,
    required this.reporterId,
    required this.reason,
    required this.createdAt,
  });

  factory ReportModel.fromMap(String id, Map<String, dynamic> map) {
    return ReportModel(
      id: id,
      videoId: map['videoId'] ?? '',
      reporterId: map['reporterId'] ?? '',
      reason: map['reason'] ?? '',
      createdAt: parseDate(map['createdAt']) ?? DateTime.now(),
    );
  }
}
