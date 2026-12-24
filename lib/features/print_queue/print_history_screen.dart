import 'package:flutter/material.dart';
import 'print_history_service.dart';
import 'print_job.dart';

class PrintHistoryScreen extends StatefulWidget {
  const PrintHistoryScreen({super.key});

  @override
  State<PrintHistoryScreen> createState() => _PrintHistoryScreenState();
}

class _PrintHistoryScreenState extends State<PrintHistoryScreen> {
  List<PrintJob> _jobs = [];
  bool _isLoading = true;

  bool get _isArabic =>
      Localizations.localeOf(context).languageCode == 'ar';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final jobs = await PrintHistoryService.getAllJobs();

      if (!mounted) return;

      setState(() {
        _jobs = jobs;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshHistory() async {
    await _loadHistory();
  }

  String _statusText(PrintJobStatus status) {
    switch (status) {
      case PrintJobStatus.pending:
        return _isArabic ? 'قيد الانتظار' : 'Pending';
      case PrintJobStatus.sending:
        return _isArabic ? 'جارٍ الإرسال' : 'Sending';
      case PrintJobStatus.accepted:
        return _isArabic ? 'تم قبول المهمة' : 'Accepted';
      case PrintJobStatus.failed:
        return _isArabic ? 'فشل الإرسال' : 'Failed';
    }
  }

  Color _statusColor(PrintJobStatus status, ColorScheme colors) {
    switch (status) {
      case PrintJobStatus.pending:
        return Colors.orange;
      case PrintJobStatus.sending:
        return colors.primary;
      case PrintJobStatus.accepted:
        return Colors.green;
      case PrintJobStatus.failed:
        return colors.error;
    }
  }

  IconData _statusIcon(PrintJobStatus status) {
    switch (status) {
      case PrintJobStatus.pending:
        return Icons.schedule_rounded;
      case PrintJobStatus.sending:
        return Icons.sync_rounded;
      case PrintJobStatus.accepted:
        return Icons.check_circle_outline_rounded;
      case PrintJobStatus.failed:
        return Icons.error_outline_rounded;
    }
  }

  String _formatDate(DateTime date) {
    final localDate = date.toLocal();

    final day = localDate.day.toString().padLeft(2, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final year = localDate.year.toString();

    final hour = localDate.hour.toString().padLeft(2, '0');
    final minute = localDate.minute.toString().padLeft(2, '0');

    return '$day/$month/$year  $hour:$minute';
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Widget _buildJobCard(PrintJob job) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusColor = _statusColor(job.status, colors);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    job.fileType == 'PDF'
                        ? Icons.picture_as_pdf_rounded
                        : Icons.image_rounded,
                    color: colors.onPrimaryContainer,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.fileName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${job.fileType} • ${_formatFileSize(job.fileSizeBytes)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Divider(color: colors.outlineVariant),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  _statusIcon(job.status),
                  size: 19,
                  color: statusColor,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _statusText(job.status),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  _isArabic
                      ? '${job.copies} نسخ'
                      : '${job.copies} copies',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.access_time_rounded,
                  size: 16,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  _formatDate(job.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (job.errorMessage != null &&
                job.errorMessage!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                job.errorMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final colors = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.print_disabled_rounded,
            size: 64,
            color: colors.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            _isArabic ? 'لا توجد مهام طباعة بعد' : 'No print jobs yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            _isArabic
                ? 'ستظهر هنا الملفات التي ترسلها للطباعة.'
                : 'Files sent for printing will appear here.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(
          _isArabic ? 'سجل الطباعة' : 'Print History',
        ),
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadHistory,
            tooltip: _isArabic ? 'تحديث' : 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _jobs.isEmpty
              ? RefreshIndicator(
                  onRefresh: _refreshHistory,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.65,
                        child: _buildEmptyState(),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _refreshHistory,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        _isArabic
                            ? 'إجمالي المهام: ${_jobs.length}'
                            : 'Total jobs: ${_jobs.length}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ..._jobs.map(_buildJobCard),
                    ],
                  ),
                ),
    );
  }
}
