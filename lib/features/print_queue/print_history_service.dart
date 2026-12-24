import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'print_job.dart';

class PrintHistoryService {
  static const String _storageKey = 'print_history';

  static Future<List<PrintJob>> getAllJobs() async {
    final prefs = await SharedPreferences.getInstance();
    final storedData = prefs.getString(_storageKey);

    if (storedData == null || storedData.isEmpty) {
      return [];
    }

    try {
      final List<dynamic> decodedData = jsonDecode(storedData);

      return decodedData
          .map(
            (item) => PrintJob.fromMap(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> addJob(PrintJob job) async {
    final jobs = await getAllJobs();

    jobs.insert(0, job);

    await _saveJobs(jobs);
  }

  static Future<void> updateJob(PrintJob updatedJob) async {
    final jobs = await getAllJobs();

    final index = jobs.indexWhere(
      (job) => job.id == updatedJob.id,
    );

    if (index == -1) return;

    jobs[index] = updatedJob;

    await _saveJobs(jobs);
  }

  static Future<void> deleteJob(String jobId) async {
    final jobs = await getAllJobs();

    jobs.removeWhere(
      (job) => job.id == jobId,
    );

    await _saveJobs(jobs);
  }

  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_storageKey);
  }

  static Future<void> _saveJobs(List<PrintJob> jobs) async {
    final prefs = await SharedPreferences.getInstance();

    final encodedData = jsonEncode(
      jobs.map((job) => job.toMap()).toList(),
    );

    await prefs.setString(_storageKey, encodedData);
  }
}
