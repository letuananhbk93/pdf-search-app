import 'package:flutter/material.dart';

import '../models/app_background_slot.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/background_settings.dart';
import '../widgets/screen_background.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const double _buttonWidth = 240;

  void _showQcOptions(BuildContext context) {
    showAppDialog<void>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('QC STANDARDS'),
        children: [
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pushNamed(context, '/about-lacquer');
            },
            child: const ListTile(
              leading: Icon(Icons.info_outline, color: AppColors.brand),
              title: Text('ABOUT LACQUER'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.pushNamed(context, '/qc');
            },
            child: const ListTile(
              leading: Icon(Icons.fact_check, color: AppColors.brand),
              title: Text('QC CHECKSHEET'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _moduleButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: _buttonWidth,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const TlcAppBarTitle('TLC DRAWINGS SEARCH APP'),
        actions: const [SettingsMenuButton()],
      ),
      body: ScreenBackground(
        slot: AppBackgroundSlot.home,
        child: Center(
          child: ScreenContentPanel(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.palette, // Icon màu sắc
                  size: 80,
                  color: AppColors.brand,
                ),
                const SizedBox(height: 20),
                const Text(
                  'Chọn module:',
                  style: TextStyle(fontSize: 20, color: AppColors.muted),
                ),
                const SizedBox(height: 40),
                _moduleButton(
                  icon: Icons.color_lens,
                  label: 'COLOR TABLE',
                  onPressed: () {
                    Navigator.pushNamed(context, '/colors'); // Navigate đến Color Table
                  },
                ),
                const SizedBox(height: 16),
                _moduleButton(
                  icon: Icons.picture_as_pdf,
                  label: 'DRAWINGS',
                  onPressed: () {
                    Navigator.pushNamed(context, '/search'); // Navigate đến PDF Search
                  },
                ),
                const SizedBox(height: 16),
                _moduleButton(
                  icon: Icons.inventory_2,
                  label: 'PACKAGE DIMS',
                  onPressed: () {
                    Navigator.pushNamed(context, '/dims'); // Navigate to Package Dims
                  },
                ),
                const SizedBox(height: 16),
                _moduleButton(
                  icon: Icons.branding_watermark,
                  label: 'LOGO / LAMP',
                  onPressed: () {
                    Navigator.pushNamed(context, '/logo'); // Navigate to LOGO / LAMP search
                  },
                ),
                const SizedBox(height: 16),
                _moduleButton(
                  icon: Icons.account_tree,
                  label: 'TIMELINE',
                  onPressed: () {
                    Navigator.pushNamed(context, '/projects'); // Navigate to Timeline
                  },
                ),
                const SizedBox(height: 16),
                _moduleButton(
                  icon: Icons.fact_check,
                  label: 'QC STANDARDS',
                  onPressed: () => _showQcOptions(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
