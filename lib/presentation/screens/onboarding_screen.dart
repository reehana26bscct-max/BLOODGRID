import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({required this.onComplete, super.key});
  final Future<void> Function() onComplete;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = const [
    _OnboardingPageData(
      icon: Icons.favorite_rounded,
      title: 'Your daily health, together',
      body: 'Keep blood pressure, glucose and vital readings organized in one calm, easy-to-read place.',
    ),
    _OnboardingPageData(
      icon: Icons.insights_rounded,
      title: 'See the bigger picture',
      body: 'Follow your readings over time with clear charts and useful daily, weekly and monthly views.',
    ),
    _OnboardingPageData(
      icon: Icons.people_alt_rounded,
      title: 'Care that stays connected',
      body: 'Keep emergency details close and invite a trusted caregiver when account linking is configured.',
    ),
  ];
  final _controller = PageController();
  int _index = 0;

  Future<void> _next() async {
    if (_index < _pages.length - 1) {
      await _controller.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
      setState(() => _index++);
    } else {
      await widget.onComplete();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 22, 26, 24),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.favorite_rounded, color: AppTheme.blue),
                const SizedBox(width: 8),
                const Text('BLOODGRID', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1.1)),
                const Spacer(),
                TextButton(
                  onPressed: widget.onComplete,
                  child: const Text('Skip', style: TextStyle(fontSize: 16)),
                ),
              ],
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (value) => setState(() => _index = value),
                itemBuilder: (_, index) => _OnboardingPage(data: _pages[index]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _pages.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: index == _index ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: index == _index ? AppTheme.blue : const Color(0xFFD8E3EE),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 25),
            FilledButton(
              onPressed: _next,
              child: Text(_index == _pages.length - 1 ? 'Get started' : 'Continue'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _OnboardingPageData {
  const _OnboardingPageData({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({required this.data});
  final _OnboardingPageData data;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: 210,
        height: 210,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            colors: [Color(0xFFE6F2FF), Color(0xFFF6FAFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Container(
            width: 126,
            height: 126,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(40),
              boxShadow: [BoxShadow(color: AppTheme.blue.withValues(alpha: .12), blurRadius: 28, offset: const Offset(0, 10))],
            ),
            child: Icon(data.icon, color: AppTheme.blue, size: 62),
          ),
        ),
      ),
      const SizedBox(height: 44),
      Text(data.title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 16),
      Text(
        data.body,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: AppTheme.muted),
      ),
    ],
  );
}
