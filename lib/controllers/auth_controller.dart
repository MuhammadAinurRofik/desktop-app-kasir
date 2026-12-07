import '../models/user_model.dart';
import '../services/database_service.dart';

class AuthController {
  final DatabaseService _dbService = DatabaseService.instance;

  Future<UserModel?> login(String username, String password) async {
    if (username.trim().isEmpty || password.trim().isEmpty) {
      return null;
    }
    return await _dbService.authenticateUser(username, password);
  }
}