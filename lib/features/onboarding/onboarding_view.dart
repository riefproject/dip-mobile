import 'package:flutter/material.dart';

import '../auth/login_view.dart';

class OnboardingView extends StatefulWidget {
  const OnboardingView({super.key});

  @override
  State<OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<OnboardingView> {
  int step = 1;
  static const int _totalSteps = 3;

  final List<IconData> _icons = [
    Icons.image_search_outlined,
    Icons.face_retouching_natural_outlined,
    Icons.add_road_outlined,
  ];

  final List<String> _titles = [
    'Pengolahan Citra Digital',
    'Deteksi AI Real-Time',
    'Analisis Infrastruktur',
  ];

  final List<String> _descriptions = [
    'Lakukan operasi morfologi, filter gambar, pengaturan warna, dan restorasi pada gambar Anda dengan mudah.',
    'Deteksi kehadiran manusia secara langsung melalui kamera dengan model AI yang disematkan secara lokal.',
    'Sistem penganalisis jalan rusak dan berlubang otomatis hanya menggunakan kamera ponsel Anda.',
  ];

  void _onNext() {
    final int nextStep = step + 1;
    if (nextStep > _totalSteps) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (BuildContext context) => const LoginView()),
      );
      return;
    }

    setState(() {
      step = nextStep;
    });
  }

  @override
  Widget build(BuildContext context) {
    final int index = step - 1;

    return Scaffold(
      backgroundColor: const Color(0xFF050608),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Pengenalan $step/$_totalSteps',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: Colors.white70),
              ),
              const Spacer(),
              Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  color: const Color(0xFF14B8A6).withAlpha(38),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF14B8A6).withAlpha(76),
                    width: 2,
                  ),
                ),
                child: Icon(
                  _icons[index],
                  size: 76,
                  color: const Color(0xFF14B8A6),
                ),
              ),
              const SizedBox(height: 48),
              Text(
                _titles[index],
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _descriptions[index],
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.white70,
                  height: 1.5,
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_totalSteps, (int dotIndex) {
                  final bool isActive = step == dotIndex + 1;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: isActive ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: isActive
                          ? const Color(0xFF14B8A6)
                          : Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF14B8A6),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _onNext,
                  child: Text(
                    step == _totalSteps ? 'Mulai Login' : 'Selanjutnya',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
