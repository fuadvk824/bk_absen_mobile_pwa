import 'dart:typed_data';

import 'package:bk_absen/model/leave_balance.dart';
import 'package:bk_absen/model/leave_category_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bk_absen/model/leave_model.dart';
import 'package:bk_absen/features/leave/data/leave_repository.dart';

final leaveRepositoryProvider = Provider((ref) => LeaveRepository());

final leavePeriodProvider = Provider<LeavePeriod>((ref) {
  return LeavePeriod.fromNow();
});

final leaveCategoryProvider =
    FutureProvider.family<List<LeaveCategoryModel>, String>((
      ref,
      startDate,
    ) async {
      final repo = ref.read(leaveRepositoryProvider);

      return repo.fetchCategories(startDate: startDate);
    });

class LeaveState {
  final List<LeaveModel> data;
  final List<LeaveBalanceModel> balances;
  final bool isLoading;
  final String? error;

  LeaveState({
    this.data = const [],
    this.balances = const [],
    this.isLoading = false,
    this.error,
  });

  LeaveState copyWith({
    List<LeaveModel>? data,
    List<LeaveBalanceModel>? balances,
    bool? isLoading,
    String? error,
  }) {
    return LeaveState(
      data: data ?? this.data,
      balances: balances ?? this.balances,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class LeavePeriod {
  final DateTime startDate;
  final DateTime endDate;
  final DateTime initialDate;

  const LeavePeriod({
    required this.startDate,
    required this.endDate,
    required this.initialDate,
  });

  factory LeavePeriod.fromNow() {
    final now = DateTime.now();

    final targetYear = now.month == 12 && now.day >= 21
        ? now.year + 1
        : now.year;

    final start = DateTime(targetYear, 1, 1);
    final end = DateTime(targetYear, 12, 20);

    final initial = now.isBefore(start)
        ? start
        : now.isAfter(end)
        ? end
        : now;

    return LeavePeriod(startDate: start, endDate: end, initialDate: initial);
  }

  String formatDate(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String get startDateString => formatDate(startDate);
  String get endDateString => formatDate(endDate);
}

final leaveProvider = StateNotifierProvider<LeaveNotifier, LeaveState>(
  (ref) => LeaveNotifier(ref.read(leaveRepositoryProvider)),
);

class LeaveNotifier extends StateNotifier<LeaveState> {
  final LeaveRepository repo;

  LeaveNotifier(this.repo) : super(LeaveState()) {
    load();
  }

  Future<void> load() async {
    try {
      state = state.copyWith(isLoading: true, error: null);

      final result = await repo.fetchLeaves();

      state = state.copyWith(
        data: result.leaves,
        balances: result.balances,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<String> submit({
    required int leaveCategoryId,
    required String startDate,
    required String endDate,
    required String reason,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    try {
      final message = await repo.submitLeave(
        leaveCategoryId: leaveCategoryId,
        startDate: startDate,
        endDate: endDate,
        reason: reason,
        fileBytes: fileBytes,
        fileName: fileName,
      );

      await load();
      return message;
    } catch (e) {
      throw Exception(e.toString());
    }
  }
}
