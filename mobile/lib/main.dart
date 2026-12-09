import 'package:material_ui/material_ui.dart';

import 'api/api_client.dart';
import 'app.dart';
import 'auth/auth_service.dart';
import 'storage/local_store.dart';
import 'todo/todo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final api = ApiClient(IoHttpTransport());
  runApp(TodoApp(auth: AuthService(api, DeviceLocalStore()), todos: TodoService(api)));
}
