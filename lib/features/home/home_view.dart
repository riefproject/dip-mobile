import 'package:flutter/material.dart';

import '../ai_vision/ai_vision_controller.dart';
import '../ai_vision/ai_vision_view.dart';
import '../vision/vision_controller.dart';
import '../vision/vision_view.dart';

/// Navbar/Halaman beranda utama yang ngelola tab bottom menu.
/// Isinya ganti-gantian modul sesuai index (AI Vision, Basic PCD, atau History).
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  late final VisionController visionController;

  @override
  void initState() {
    super.initState();
    visionController = VisionController();
  }

  @override
  void dispose() {
    visionController.dispose();
    super.dispose();
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 11) {
      return 'Selamat Pagi,';
    } else if (hour < 15) {
      return 'Selamat Siang,';
    } else if (hour < 18) {
      return 'Selamat Sore,';
    } else {
      return 'Selamat Malam,';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF050608),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_getGreeting()} Admin',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Pilih Modul AI & PCD',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 48),
              _buildSectionHeader(context, 'Pengolahan Citra Dasar'),
              const SizedBox(height: 16),
              _MenuCard(
                title: 'Pengolahan Citra Digital (PCD)',
                description:
                    'Alat lengkap untuk mengolah gambar, aritmatika, filter, hingga operasi morfologi.',
                icon: Icons.image_outlined,
                color: const Color(0xFF14B8A6),
                onTap: () {
                  _showPcdSourceOptions(context);
                },
              ),
              const SizedBox(height: 32),
              _buildSectionHeader(context, 'AI Vision'),
              const SizedBox(height: 16),
              _MenuCard(
                title: 'Human Detection',
                description:
                    'Deteksi object manusia real-time berbasis model AI cerdas.',
                icon: Icons.person_search_outlined,
                color: const Color(0xFF3B82F6),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const AiVisionView(mode: AiVisionMode.human),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              _MenuCard(
                title: 'Cari Jalan Berlubang',
                description:
                    'Identifikasi otomatis jalan yang rusak atau berlubang.',
                icon: Icons.add_road_outlined,
                color: const Color(0xFFF59E0B),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const AiVisionView(mode: AiVisionMode.pothole),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPcdSourceOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF10151B),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Mulai Pengolahan Citra',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: Colors.white,
                  ),
                  title: const Text(
                    'Buka Kamera',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    visionController.setViewUIState(isCameraMode: true);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            VisionView(controller: visionController),
                      ),
                    );
                  },
                ),
                const Divider(color: Colors.white12),
                ListTile(
                  leading: const Icon(
                    Icons.image_outlined,
                    color: Colors.white,
                  ),
                  title: const Text(
                    'Pilih dari Galeri',
                    style: TextStyle(color: Colors.white),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    visionController.setViewUIState(isCameraMode: false);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            VisionView(controller: visionController),
                      ),
                    );
                    await visionController.pickSourceFromGallery();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title.toUpperCase(),
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        color: Colors.white54,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF10151B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white.withAlpha(20)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: color.withAlpha(38),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.chevron_right_rounded,
                color: Colors.white.withAlpha(76),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
