import 'package:material_ui/material_ui.dart';

import 'app/bloodgrid_app.dart';
import 'core/services/firebase_bootstrap.dart';
import 'core/services/health_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  String? firebaseError;
  try {
    firebaseReady = await FirebaseBootstrap.initialize();
  } catch (error) {
    firebaseError = error.toString();
  }
  runApp(
    BloodgridApp(
      repository: SecureHealthRepository(firebaseReady: firebaseReady),
      firebaseReady: firebaseReady,
      firebaseError: firebaseError,
    ),
  );
}
