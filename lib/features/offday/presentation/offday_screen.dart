import 'package:bk_absen/features/offday/presentation/widgets/colleague_offday_list.dart';
import 'package:bk_absen/features/offday/presentation/widgets/offday_info.dart';
import 'package:bk_absen/utils/app_colors.dart';
import 'package:bk_absen/utils/toast_helper.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bk_absen/features/offday/presentation/widgets/offday_calendar.dart';
import 'package:bk_absen/features/offday/presentation/widgets/offday_legend.dart';
import 'package:bk_absen/features/offday/presentation/widgets/offday_reason_field.dart';
import 'package:bk_absen/features/offday/presentation/widgets/offday_submit_button.dart';
import 'package:bk_absen/features/offday/presentation/widgets/selected_offday_list.dart';
import 'package:bk_absen/features/offday/provider/offday_provider.dart';
import 'package:intl/intl.dart';

class OffdayScreen extends ConsumerStatefulWidget {
  final String title;

  const OffdayScreen({super.key, required this.title});

  @override
  ConsumerState<OffdayScreen> createState() => _OffdayScreenState();
}

class _OffdayScreenState extends ConsumerState<OffdayScreen> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _submitSectionKey = GlobalKey();
  final FocusNode _reasonFocusNode = FocusNode();

  final TextEditingController _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();
    _focusedDay = DateTime(now.year, now.month, now.day);
    _selectedDay = _focusedDay;

    _reasonFocusNode.addListener(() {
      if (_reasonFocusNode.hasFocus && mounted) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted || !_reasonFocusNode.hasFocus) return;

          _scrollToSubmitSection();
        });
      }
    });
  }

  @override
  void dispose() {
    _reasonFocusNode.dispose();
    _reasonController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToSubmitSection() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final keyContext = _submitSectionKey.currentContext;

      if (keyContext == null) return;

      Scrollable.ensureVisible(
        keyContext,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        alignment: 1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(offdayProvider);
    final notifier = ref.read(offdayProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                widget.title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.light,
                  fontWeight: FontWeight.w600,
                  fontSize: 20,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const OffdayInfo(),
          ],
        ),

        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              bottom: true,
              child: RefreshIndicator(
                onRefresh: () async {
                  await notifier.load(year: _focusedDay.year);
                },
                child: ListView(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    top: 16,
                    bottom: 24,
                  ),
                  children: [
                    OffdayCalendar(
                      focusedDay: _focusedDay,
                      selectedDay: _selectedDay,
                      state: state,
                      notifier: notifier,
                      onDaySelected: (selectedDay, focusedDay) {
                        setState(() {
                          _selectedDay = selectedDay;
                          _focusedDay = focusedDay;
                        });
                      },
                      onPageChanged: (focusedDay) {
                        setState(() {
                          _focusedDay = focusedDay;
                        });
                      },
                    ),

                    const SizedBox(height: 14),

                    _OffdayPeriodInfo(state: state),

                    const SizedBox(height: 20),

                    const SizedBox(height: 20),
                    const OffdayLegend(),
                    const SizedBox(height: 24),

                    ColleagueOffdayList(state: state),

                    const SizedBox(height: 24),

                    SelectedOffdayList(state: state, notifier: notifier),

                    if (state.selectedChanges.isNotEmpty) ...[
                      const SizedBox(height: 20),

                      Container(
                        key: _submitSectionKey,
                        child: Column(
                          children: [
                            OffdayReasonField(
                              controller: _reasonController,
                              focusNode: _reasonFocusNode,
                            ),

                            const SizedBox(height: 16),

                            OffdaySubmitButton(
                              state: state,
                              onPressed: () => _submit(context, notifier),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),
                    ],
                  ],
                ),
              ),
            ),
    );
  }

  Future<void> _submit(BuildContext context, OffdayNotifier notifier) async {
    final reason = _reasonController.text.trim();

    if (reason.isEmpty) {
      ToastHelper.warning(context, message: 'Alasan pengajuan wajib diisi.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi Pengajuan'),
          content: Text(
            'Yakin ingin mengajukan '
            '${ref.read(offdayProvider).selectedChanges.length} '
            'perubahan tanggal?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Ajukan'),
            ),
          ],
        );
      },
    );

    if (!context.mounted || confirmed != true) {
      return;
    }

    try {
      final message = await notifier.submit(reason: reason);

      if (!context.mounted) {
        return;
      }

      _reasonController.clear();

      ToastHelper.success(context, message: message);
    } catch (e) {
      if (!context.mounted) {
        return;
      }

      if (e is DioException) {
        ToastHelper.errorFromDio(context, e);
      } else {
        ToastHelper.error(
          context,
          message: e.toString().replaceFirst('Exception: ', ''),
        );
      }
    }
  }
}

class _OffdayPeriodInfo extends StatelessWidget {
  const _OffdayPeriodInfo({required this.state});

  final OffdayState state;

  String _formatDate(String date) {
    try {
      return DateFormat('dd MMMM yyyy', 'id_ID').format(DateTime.parse(date));
    } catch (_) {
      return date;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPeriod =
        state.periodStart.isNotEmpty && state.periodEnd.isNotEmpty;

    final title = !state.canSubmit
        ? 'Pengajuan Belum Tersedia'
        : state.isNextPeriod
        ? 'Pengajuan Periode Berikutnya'
        : 'Pengajuan Periode Berjalan';

    final description = !state.canSubmit
        ? 'Jadwal kerja untuk periode pengajuan belum tersedia. '
              'Silakan tunggu sampai jadwal kerja dibuat.'
        : 'Anda dapat mengajukan perubahan jadwal libur '
              'untuk periode ini.';

    final color = !state.canSubmit ? Colors.orange : Colors.green;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            !state.canSubmit
                ? Icons.info_outline
                : Icons.calendar_month_outlined,
            color: color,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: color,
                  ),
                ),
                if (hasPeriod) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${_formatDate(state.periodStart)} - '
                    '${_formatDate(state.periodEnd)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
