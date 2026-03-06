import 'package:cloud_firestore/cloud_firestore.dart';

class StudyRoom {
  final String id;
  final String name;
  final String description;
  final String subject;
  final String ownerId;
  final String ownerName;
  final List<String> members;
  final int maxMembers;
  final bool isActive;
  final bool isLive;
  final int viewerCount;
  final DateTime? createdAt;

  StudyRoom({
    required this.id,
    required this.name,
    required this.description,
    this.subject = '',
    required this.ownerId,
    this.ownerName = '',
    required this.members,
    this.maxMembers = 10,
    this.isActive = true,
    this.isLive = false,
    this.viewerCount = 0,
    this.createdAt,
  });

  factory StudyRoom.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return StudyRoom(
      id: doc.id,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      subject: data['subject'] ?? '',
      ownerId: data['ownerId'] ?? '',
      ownerName: data['ownerName'] ?? '',
      members: List<String>.from(data['members'] ?? []),
      maxMembers: (data['maxMembers'] as num?)?.toInt() ?? 10,
      isActive: data['isActive'] ?? true,
      isLive: data['isLive'] ?? false,
      viewerCount: (data['viewerCount'] as num?)?.toInt() ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  bool get isFull => members.length >= maxMembers;
  int get memberCount => members.length;
}
