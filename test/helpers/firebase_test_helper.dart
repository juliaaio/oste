import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockFirebaseAppPlatform extends FirebaseAppPlatform {
  _MockFirebaseAppPlatform(super.name, super.options);
}

class _MockFirebasePlatform extends FirebasePlatform {
  final Map<String, FirebaseAppPlatform> _apps = {};

  @override
  Future<FirebaseAppPlatform> initializeApp({
    String? name,
    FirebaseOptions? options,
  }) async {
    final appName = name ?? defaultFirebaseAppName;
    final app = _MockFirebaseAppPlatform(
      appName,
      options ??
          const FirebaseOptions(
            apiKey: 'test-api-key',
            appId: '1:1234567890:android:test',
            messagingSenderId: '1234567890',
            projectId: 'oste-test',
          ),
    );
    _apps[appName] = app;
    return app;
  }

  @override
  FirebaseAppPlatform app([String name = defaultFirebaseAppName]) {
    return _apps[name] ??
        _MockFirebaseAppPlatform(
          name,
          const FirebaseOptions(
            apiKey: 'test-api-key',
            appId: '1:1234567890:android:test',
            messagingSenderId: '1234567890',
            projectId: 'oste-test',
          ),
        );
  }

  @override
  List<FirebaseAppPlatform> get apps => _apps.values.toList();
}

Future<void> setupFirebaseMocksForTest() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  FirebasePlatform.instance = _MockFirebasePlatform();
  await Firebase.initializeApp();
}
