import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';

class SaveUserUseCase {
  final AuthRepository repository;
  SaveUserUseCase(this.repository);

  /// No-op at domain level — saving happens inside the repository impl.
  /// Keeping this for DI compatibility.
  Future<Either<Failure, void>> call(UserEntity user) async {
    return const Right(null);
  }
}
