import 'package:google_sign_in/google_sign_in.dart';
import 'package:habitt/firebase_options.dart';

/// Email of the Google account Drive backup is connected with (SharedPreferences,
/// written by BackupProvider). Absent when Drive isn't connected.
const kDriveAccountEmailPref = 'backup_user_email';

Future<void>? _initialization;

/// Initializes Google Sign-In once for the whole app: the plugin may only be
/// initialized a single time, and both Drive backup and Habitt Sync use it.
/// Shows no UI. A failed attempt can be retried by calling this again.
Future<void> ensureGoogleSignInInitialized() {
  final running = _initialization;
  if (running != null) return running;
  final attempt = GoogleSignIn.instance.initialize(
    clientId: DefaultFirebaseOptions.ios.iosClientId,
    serverClientId:
        '752709751941-vt92fpp7ge9gs8cs4rrnlvrkk84aekmc.apps.googleusercontent.com',
  );
  _initialization = attempt;
  return attempt.catchError((Object e) {
    _initialization = null;
    throw e;
  });
}
