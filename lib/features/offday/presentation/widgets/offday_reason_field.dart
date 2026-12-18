
import 'package:bk_absen/utils/app_colors.dart';
import 'package:flutter/material.dart';

class OffdayReasonField extends StatelessWidget {
  const OffdayReasonField({
    super.key,
    required this.controller,
    required this.focusNode,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Alasan Pengajuan',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 8),

        TextField(
          controller: controller,
          focusNode: focusNode,

          // Memastikan keyboard bisa dipanggil kembali
          // setiap kali kolom disentuh.
          onTap: () {
            if (!focusNode.hasFocus) {
              focusNode.requestFocus();
            }
          },

          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          minLines: 4,
          maxLines: 4,
          maxLength: 1000,

          decoration: InputDecoration(
            hintText: 'Masukkan alasan pengajuan...',
            alignLabelWithHint: true,
            counterText: null,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
