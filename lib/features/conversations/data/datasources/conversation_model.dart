import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/conversation_entity.dart';

class ConversationModel extends ConversationEntity {
  const ConversationModel({
    required super.id,
    required super.ownerUid,
    required super.title,
    required super.createdAt,
    required super.updatedAt,
    super.lastMessage,
  });

  factory ConversationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ConversationModel(
      id: doc.id,
      ownerUid: data['ownerUid'] as String? ?? '',
      title: data['title'] as String? ?? 'New Chat',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastMessage: data['lastMessage'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'ownerUid': ownerUid,
        'title': title,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
        if (lastMessage != null) 'lastMessage': lastMessage,
      };

  factory ConversationModel.fromJson(Map<String, dynamic> json) =>
      ConversationModel(
        id: json['id'] as String,
        ownerUid: json['ownerUid'] as String,
        title: json['title'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        updatedAt: DateTime.parse(json['updatedAt'] as String),
        lastMessage: json['lastMessage'] as String?,
      );

  Map<String, dynamic> toCacheJson() => {
        'id': id,
        'ownerUid': ownerUid,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'lastMessage': lastMessage,
      };
}
