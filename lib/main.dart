import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'account.dart';
import 'customer.dart';
import 'models.dart';
import 'restaurant_store.dart';
import 'staff.dart';
import 'ui.dart';

const emulator = bool.fromEnvironment('USE_EMULATORS', defaultValue: true);
const emulatorHost = String.fromEnvironment(
  'EMULATOR_HOST',
  defaultValue: '10.0.2.2',
);
const cloudProject = String.fromEnvironment('FIREBASE_PROJECT_ID');
const cloudAppId = String.fromEnvironment('FIREBASE_APP_ID');
const cloudApiKey = String.fromEnvironment('FIREBASE_API_KEY');
const cloudSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');

Future<(FirebaseAuth, RestaurantStore)> connect() async {
  if (!emulator &&
      [
        cloudProject,
        cloudAppId,
        cloudApiKey,
        cloudSenderId,
      ].any((value) => value.isEmpty)) {
    throw StateError(
      'The cloud build needs the four Firebase values described in the setup guide.',
    );
  }
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      projectId: emulator ? 'demo-p07-restaurant' : cloudProject,
      appId: emulator ? '1:1234567890:android:0123456789abcdef' : cloudAppId,
      apiKey: emulator
          ? 'AIzaSyDemoOnlyNotARealFirebaseApiKey123'
          : cloudApiKey,
      messagingSenderId: emulator ? '1234567890' : cloudSenderId,
    ),
  );
  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  if (emulator) {
    await auth.useAuthEmulator(emulatorHost, 9099, automaticHostMapping: false);
    db.settings = const Settings(host: '$emulatorHost:8080', sslEnabled: false);
  }
  return (auth, RestaurantStore(db));
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(RestaurantApp(connection: connect()));
}

class RestaurantApp extends StatelessWidget {
  const RestaurantApp({required this.connection, super.key});
  final Future<(FirebaseAuth, RestaurantStore)> connection;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.fromSeed(
      seedColor: ink,
      primary: ink,
      secondary: orange,
      surface: cream,
    );
    return MaterialApp(
      title: 'Cairo Table',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: colors,
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: ink,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: const Color(0xfffffcf7),
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xffe8ddcd)),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xfffffcf7),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            color: ink,
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1,
          ),
          headlineSmall: TextStyle(color: ink, fontWeight: FontWeight.w700),
          titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
      ),
      home: FutureBuilder(
        future: connection,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Scaffold(
              body: Notice(
                Icons.settings_outlined,
                'Firebase setup needed',
                errorText(snapshot.error!),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          final (auth, store) = snapshot.data!;
          return Live(
            auth.authStateChanges,
            (user) => AccountNavigator(
              key: ValueKey(user?.uid),
              home: user == null
                  ? AccountForm(auth: auth)
                  : Session(auth: auth, store: store, user: user),
            ),
          );
        },
      ),
    );
  }
}

class AccountNavigator extends StatefulWidget {
  const AccountNavigator({required this.home, super.key});
  final Widget home;

  @override
  State<AccountNavigator> createState() => _AccountNavigatorState();
}

class _AccountNavigatorState extends State<AccountNavigator> {
  final navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<void>(
    onPopWithResult: (_) => navigator.currentState?.maybePop(),
    child: Navigator(
      key: navigator,
      onGenerateRoute: (_) =>
          MaterialPageRoute<void>(builder: (_) => widget.home),
    ),
  );
}

class Session extends StatefulWidget {
  const Session({
    required this.auth,
    required this.store,
    required this.user,
    super.key,
  });
  final FirebaseAuth auth;
  final RestaurantStore store;
  final User user;

  @override
  State<Session> createState() => _SessionState();
}

class _SessionState extends State<Session> {
  final cart = Cart();
  bool creating = false;
  Object? profileError;

  Future<void> createProfile() async {
    if (creating) return;
    setState(() {
      creating = true;
      profileError = null;
    });
    try {
      await widget.store.ensureProfile(widget.user);
    } catch (failure) {
      if (mounted) setState(() => profileError = failure);
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  @override
  void dispose() {
    cart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Live(() => widget.store.users.doc(widget.user.uid).snapshots(), (doc) {
        final data = doc.data();
        if (data == null) {
          if (!creating && profileError == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !creating && profileError == null) createProfile();
            });
          }
          return Scaffold(
            appBar: AppBar(
              title: const Wordmark(),
              actions: [
                TextButton(
                  onPressed: widget.auth.signOut,
                  child: const Text('Sign out'),
                ),
              ],
            ),
            body: profileError == null
                ? const Center(child: CircularProgressIndicator())
                : Notice(
                    Icons.person_off_outlined,
                    'Couldn’t set up your profile',
                    errorText(profileError!),
                    action: FilledButton(
                      onPressed: createProfile,
                      child: const Text('Retry'),
                    ),
                  ),
          );
        }

        Widget profile() => ProfilePage(
          auth: widget.auth,
          store: widget.store,
          user: widget.user,
          profile: data,
        );
        if (data['role'] == 'staff') {
          return StaffDashboard(store: widget.store, profile: profile);
        }
        return CustomerHome(
          store: widget.store,
          cart: cart,
          uid: widget.user.uid,
          name: data['name'] as String,
          profile: profile,
        );
      });
}
