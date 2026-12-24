import 'dart:async';
import 'dart:typed_data';
import '../../printer_scanner/ipp_print_service.dart';
import 'print_history_service.dart';
import 'print_job.dart';

class PrintQueueService {
  static final List<_QueuedPrintTask> _queue = [];

  static bool _isProcessing = false;
  static int _idCounter = 0;

  static Future<String> enqueue({
    required Uint8List fileBytes,
    required String fileName,
    required String mimeType,
    int copies = 1,
    String paperSize = 'iso_a4_210x297mm',
    int orientation = 3,
  }) async {
    if (fileBytes.isEmpty) {
      throw ArgumentError('The selected file is empty.');
    }

    if (!['application/pdf', 'image/png', 'image/jpeg']
        .contains(mimeType)) {
      throw ArgumentError('Unsupported file type.');
    }

    if (copies < 1 || copies > 99) {
      throw ArgumentError('Invalid number of copies.');
    }

    final id = '${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';

    final job = PrintJob(
      id: id,
      fileName: fileName,
      fileType: mimeType == 'application/pdf' ? 'PDF' : 'Image',
      fileSizeBytes: fileBytes.length,
      copies: copies,
      createdAt: DateTime.now(),
      status: PrintJobStatus.pending,
    );

    await PrintHistoryService.addJob(job);

    _queue.add(
      _QueuedPrintTask(
        job: job,
        fileBytes: fileBytes,
        mimeType: mimeType,
        paperSize: paperSize,
        orientation: orientation,
      ),
    );

    unawaited(_processQueue());

    return id;
  }

  static Future<void> _processQueue() async {
    if (_isProcessing) return;

    _isProcessing = true;

    try {
      while (_queue.isNotEmpty) {
        final task = _queue.removeAt(0);

        await PrintHistoryService.updateJob(
          task.job.copyWith(
            status: PrintJobStatus.sending,
          ),
        );

        bool success = false;

        try {
          if (task.mimeType == 'application/pdf') {
            success = await IppPrintService.printPdf(
              pdfBytes: task.fileBytes,
              jobName: task.job.fileName,
              copies: task.job.copies,
              paperSize: task.paperSize,
              orientation: task.orientation,
            );
          } else {
            success = await IppPrintService.printImage(
              imageBytes: task.fileBytes,
              mimeType: task.mimeType,
              jobName: task.job.fileName,
              copies: task.job.copies,
              paperSize: task.paperSize,
              orientation: task.orientation,
            );
          }
        } catch (error) {
          await PrintHistoryService.updateJob(
            task.job.copyWith(
              status: PrintJobStatus.failed,
              errorMessage: error.toString(),
            ),
          );

          continue;
        }

        await PrintHistoryService.updateJob(
          task.job.copyWith(
            status: success
                ? PrintJobStatus.accepted
                : PrintJobStatus.failed,
            errorMessage: success ? null : 'Print request failed.',
          ),
        );
      }
    } finally {
      _isProcessing = false;

      if (_queue.isNotEmpty) {
        unawaited(_processQueue());
      }
    }
  }

  static int get waitingCount => _queue.length;

  static bool get isProcessing => _isProcessing;
}

class _QueuedPrintTask {
  final PrintJob job;
  final Uint8List fileBytes;
  final String mimeType;
  final String paperSize;
  final int orientation;

  const _QueuedPrintTask({
    required this.job,
    required this.fileBytes,
    required this.mimeType,
    required this.paperSize,
    required this.orientation,
  });
}
