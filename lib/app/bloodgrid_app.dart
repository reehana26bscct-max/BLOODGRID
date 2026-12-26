import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../core/services/health_repository.dart';
import '../core/theme/app_theme.dart';
import '../domain/health_reading.dart';
import '../presentation/screens/auth_screen.dart';
import '../presentation/screens/dashboard_screen.dart';
import '../presentation/screens/history_screen.dart';
import '../presentation/screens/onboarding_screen.dart';
import '../presentation/screens/profile_screen.dart';
import '../presentation/screens/reading_entry_screen.dart';
import '../presentation/screens/trends_screen.dart';
import '../presentation/widgets/app_widgets.dart';

class BloodgridApp extends StatefulWidget {
  const BloodgridApp({
    required this.repository,
    required this.firebaseReady,
    this.firebaseError,
    super.key,
  });

  final HealthRepository repository;
  final bool firebaseReady;
  final String? firebaseError;

  @override
  State<BloodgridApp> createState() => _BloodgridAppState();
}

class _BloodgridAppState extends State<BloodgridApp> {
  bool _loading = true;
  bool _showSplash = true;
  bool _onboardingDone = false;
  bool _guest = true;
  bool _enteredApp = false;
  int _tab = 0;
  List<HealthReading> _readings = [];
  SeniorProfile _profile = const SeniorProfile();
  String? _loadError;
  String? _syncNotice;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
        _showSplash = true;
      });
    }
    try {
      final values = await Future.wait<Object>([
        widget.repository.getOnboardingComplete(),
        widget.repository.getReadings(),
        widget.repository.getProfile(),
      ]);
      final hasSession =
          widget.firebaseReady && FirebaseAuth.instance.currentUser != null;
      if (!mounted) return;
      setState(() {
        _onboardingDone = values[0] as bool;
        _readings = values[1] as List<HealthReading>;
        _profile = values[2] as SeniorProfile;
        _guest = !hasSession;
        _enteredApp = hasSession;
        _loading = false;
      });
      if (hasSession) {
        _startCloudSync();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loadError = 'Unable to open your secure health record: $error';
          _loading = false;
        });
      }
    }
    Timer(const Duration(milliseconds: 1700), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  Future<void> _refresh() async {
    final readings = await widget.repository.getReadings();
    final profile = await widget.repository.getProfile();
    if (mounted) {
      setState(() {
        _readings = readings;
        _profile = profile;
      });
    }
  }

  Future<void> _finishOnboarding() async {
    await widget.repository.setOnboardingComplete();
    if (mounted) {
      setState(() => _onboardingDone = true);
    }
  }

  void _enterGuest() {
    setState(() {
      _guest = true;
      _enteredApp = true;
      _tab = 0;
    });
  }

  Future<void> _authenticated() async {
    setState(() {
      _guest = false;
      _enteredApp = true;
      _tab = 0;
    });
    await _refresh();
    _startCloudSync();
  }

  void _startCloudSync() {
    if (!widget.firebaseReady ||
        FirebaseAuth.instance.currentUser == null ||
        _syncing) {
      return;
    }
    _syncing = true;
    unawaited(() async {
      try {
        await widget.repository.sync().timeout(const Duration(seconds: 12));
        await _refresh();
        if (mounted) setState(() => _syncNotice = null);
      } catch (error) {
        if (mounted) setState(() => _syncNotice = 'Cloud sync is pending: $error');
      } finally {
        _syncing = false;
      }
    }());
  }

  Future<void> _logout() async {
    if (widget.firebaseReady) await FirebaseAuth.instance.signOut();
    if (mounted) {
      setState(() {
        _guest = true;
        _enteredApp = false;
        _tab = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BLOODGRID',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: _loading
          ? const _LoadingScreen()
          : _loadError != null
          ? _ErrorScreen(message: _loadError!, retry: _load)
          : _showSplash
          ? const _SplashScreen()
          : !_onboardingDone
          ? OnboardingScreen(onComplete: _finishOnboarding)
          : _enteredApp
          ? _mainScaffold()
          : AuthScreen(
              firebaseReady: widget.firebaseReady,
              firebaseError: widget.firebaseError,
              onGuest: _enterGuest,
              onAuthenticated: _authenticated,
            ),
    );
  }

  Widget _mainScaffold() {
    final pages = [
      DashboardScreen(
        readings: _readings,
        profile: _profile,
        onAdd: _addReading,
        onViewHistory: () => setState(() => _tab = 1),
      ),
      HistoryScreen(
        readings: _readings,
        onDelete: _deleteReading,
        onAdd: _addReading,
      ),
      TrendsScreen(readings: _readings),
      ProfileScreen(
        profile: _profile,
        readings: _readings,
        guest: _guest,
        firebaseReady: widget.firebaseReady,
        repository: widget.repository,
        onProfileChanged: _refresh,
        onCloudSyncRequested: _startCloudSync,
        onLogout: _logout,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (_syncNotice != null)
              MaterialBanner(
                content: Text(_syncNotice!),
                leading: const Icon(Icons.cloud_off_outlined),
                actions: [
                  TextButton(
                    onPressed: _startCloudSync,
                    child: const Text('Retry'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _syncNotice = null),
                    child: const Text('Dismiss'),
                  ),
                ],
              ),
            Expanded(child: IndexedStack(index: _tab, children: pages)),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.receipt_long_rounded), label: 'Readings'),
          NavigationDestination(icon: Icon(Icons.insights_rounded), label: 'Trends'),
          NavigationDestination(icon: Icon(Icons.person_outline_rounded), label: 'Profile'),
        ],
      ),
    );
  }

  Future<void> _addReading(ReadingType type) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReadingEntryScreen(type: type, repository: widget.repository),
      ),
    );
    if (saved == true) {
      await _refresh();
      _startCloudSync();
    }
  }

  Future<void> _deleteReading(String id) async {
    try {
      await widget.repository.deleteReading(id);
      await _refresh();
      _startCloudSync();
    } catch (error) {
      if (mounted) {
        showMessage(context, 'Could not delete reading: $error');
      }
    }
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Center(child: CircularProgressIndicator()),
  );
}

class _ErrorScreen extends StatelessWidget {
  const _ErrorScreen({required this.message, required this.retry});
  final String message;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 48, color: AppTheme.blue),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: retry, child: const Text('Try again')),
          ],
        ),
      ),
    ),
  );
}

class _SplashScreen extends StatefulWidget {
  const _SplashScreen();

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppTheme.navy,
    body: Center(
      child: FadeTransition(
        opacity: CurvedAnimation(parent: _controller, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween<double>(begin: .82, end: 1).animate(
            CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                ),
                child: const Icon(Icons.favorite_rounded, color: AppTheme.blue, size: 50),
              ),
              const SizedBox(height: 22),
              const Text(
                'BLOODGRID',
                style: TextStyle(color: Colors.white, fontSize: 26, letterSpacing: 3, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your health, in one caring place',
                style: TextStyle(color: Color(0xFFD8E9FB), fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
