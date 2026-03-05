import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/errors/exceptions.dart';
import 'user_model.dart';

abstract class UserRemoteDataSource {
  Future<void> saveUser(UserModel user);
}

class UserRemoteDataSourceImpl implements UserRemoteDataSource {
  final FirebaseFirestore firestore;
  UserRemoteDataSourceImpl({required this.firestore});

  @override
  Future<void> saveUser(UserModel user) async {
    try {
      await firestore.collection('users').doc(user.uid).set(
        {
          'uid': user.uid,
          'email': user.email,
          'displayName': user.displayName,
          'photoUrl': user.photoUrl,
          'isAnonymous': user.isAnonymous,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (e) {
      throw ServerException('Failed to save user profile: $e');
    }
  }
}
