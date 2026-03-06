import 'package:cloud_firestore/cloud_firestore.dart';

class StudySession {
  final String id;
  final String userId;
  final String subject;
  final String? roomId;
  final DateTime? startTime;
  final DateTime? endTime;
  final int duration; // 분 단위
  final double focusScore; // 0.0 ~ 1.0
  final int xpEarned;
  final bool isActive;
  final DateTime? createdAt;

  StudySession({
    required this.id,
    required this.userId,
    required this.subject,
    this.roomId,
    this.startTime,
    this.endTime,
    this.duration = 0,
    this.focusScore = 0.0,
    this.xpEarned = 0,
    this.isActive = false,
    this.createdAt,
  });

  factory StudySession.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return StudySession(
      id: doc.id,
      userId: data['userId'] ?? '',
      subject: data['subject'] ?? '',
      roomId: data['roomId'],
      startTime: (data['startTime'] as Timestamp?)?.toDate(),
      endTime: (data['endTime'] as Timestamp?)?.toDate(),
      duration: (data['duration'] as num?)?.toInt() ?? 0,
      focusScore: (data['focusScore'] as num?)?.toDouble() ?? 0.0,
      xpEarned: (data['xpEarned'] as num?)?.toInt() ?? 0,
      isActive: data['isActive'] ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'subject': subject,
      'roomId': roomId,
      'startTime': startTime != null ? Timestamp.fromDate(startTime!) : null,
      'endTime': endTime != null ? Timestamp.fromDate(endTime!) : null,
      'duration': duration,
      'focusScore': focusScore,
      'xpEarned': xpEarned,
      'isActive': isActive,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
    };
  }
}
