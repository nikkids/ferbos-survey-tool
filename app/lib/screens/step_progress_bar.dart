// main.dart
import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Step Progress Bar Demo',
      theme: ThemeData(primarySwatch: Colors.indigo, fontFamily: 'Poppins'),
      home: const StepScreen(),
    );
  }
}

class StepScreen extends StatefulWidget {
  const StepScreen({Key? key}) : super(key: key);

  @override
  State<StepScreen> createState() => _StepScreenState();
}

class _StepScreenState extends State<StepScreen> {
  // Daftar langkah-langkah dalam proses.
  final _steps = ['Info Dasar', 'Detail Alamat', 'Verifikasi', 'Selesai'];

  // Melacak langkah yang sedang aktif.
  int _currentStep = 0;

  void _onStepTapped(int index) {
    setState(() {
      _currentStep = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Improved Step Progress'), elevation: 0),
      backgroundColor: Colors.grey[100],
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lengkapi Pendaftaran',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              'Silakan ikuti langkah-langkah di bawah ini.',
              style: TextStyle(fontSize: 16, color: Colors.black54),
            ),
            const SizedBox(height: 24),
            // Widget StepProgressBar yang sudah diperbarui
            StepProgressBar(
              steps: _steps,
              currentStep: _currentStep,
              onStepTapped: _onStepTapped,
            ),
            const SizedBox(height: 32),
            // Konten dinamis berdasarkan langkah yang dipilih
            Center(
              child: Text(
                'Konten untuk: ${_steps[_currentStep]}',
                style: const TextStyle(fontSize: 20, color: Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// step_progress_bar.dart (Updated "Chip" Style)
class StepProgressBar extends StatelessWidget {
  final List<String> steps;
  final int currentStep;
  final ValueChanged<int> onStepTapped;

  const StepProgressBar({
    Key? key,
    required this.steps,
    required this.currentStep,
    required this.onStepTapped,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(steps.length, (index) {
        final bool isActive = index == currentStep;
        final bool isCompleted = index < currentStep;

        // --- Logika Visual Baru ---
        Color backgroundColor;
        Color contentColor;
        Border? border;
        FontWeight fontWeight;

        if (isActive) {
          // Tampilan untuk langkah yang sedang AKTIF
          backgroundColor = Theme.of(context).primaryColor;
          contentColor = Colors.white;
          fontWeight = FontWeight.bold;
          border = null;
        } else if (isCompleted) {
          // Tampilan untuk langkah yang sudah SELESAI
          backgroundColor = Colors.grey.shade200;
          contentColor = Colors.black54;
          fontWeight = FontWeight.normal;
          border = null;
        } else {
          // Tampilan untuk langkah yang BELUM DIKERJAKAN
          backgroundColor = Colors.white;
          contentColor = Colors.grey.shade600;
          fontWeight = FontWeight.normal;
          border = Border.all(color: Colors.grey.shade300);
        }

        return Expanded(
          child: InkWell(
            onTap: () => onStepTapped(index),
            // Bentuk border radius yang lebih modern
            borderRadius: BorderRadius.circular(30),
            child: Container(
              // Memberi jarak antar "chip"
              margin: const EdgeInsets.symmetric(horizontal: 4.0),
              padding: const EdgeInsets.symmetric(
                vertical: 8.0,
                horizontal: 12.0,
              ),
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: BorderRadius.circular(30),
                border: border,
                // Bayangan halus untuk memberi kesan "timbul"
                boxShadow: [
                  if (!isActive)
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Ikon tidak lagi menggunakan ceklis, hanya lingkaran
                  Icon(Icons.circle, color: contentColor, size: 10),
                  const SizedBox(width: 8),
                  // Flexible agar teks tidak overflow
                  Flexible(
                    child: Text(
                      steps[index],
                      style: TextStyle(
                        fontWeight: fontWeight,
                        color: contentColor,
                        fontSize: 12,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}
