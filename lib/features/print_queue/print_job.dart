enum PrintJobStatus {
  pending,
  sending,
  accepted,
  failed,
}

class PrintJob {
  final String id;
  final String fileName;
  final String fileType;
  final int fileSizeBytes;
  final int copies;
  final DateTime createdAt;
  final PrintJobStatus status;
  final String? errorMessage;

  const PrintJob({
    required this.id,
    required this.fileName,
    required this.fileType,
    required this.fileSizeBytes,
    required this.copies,
    required this.createdAt,
    required this.status,
    this.errorMessage,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fileName': fileName,
      'fileType': fileType,
      'fileSizeBytes': fileSizeBytes,
      'copies': copies,
      'createdAt': createdAt.toIso8601String(),
      'status': status.name,
      'errorMessage': errorMessage,
    };
  }

  factory PrintJob.fromMap(Map<String, dynamic> map) {
    return PrintJob(
      id: map['id'] as String,
      fileName: map['fileName'] as String,
      fileType: map['fileType'] as String,
      fileSizeBytes: map['fileSizeBytes'] as int,
      copies: map['copies'] as int,
      createdAt: DateTime.parse(map['createdAt'] as String),
      status: PrintJobStatus.values.firstWhere(
        (value) => value.name == map['status'],
        orElse: () => PrintJobStatus.failed,
      ),
      errorMessage: map['errorMessage'] as String?,
    );
  }

  PrintJob copyWith({
    PrintJobStatus? status,
    String? errorMessage,
  }) {
    return PrintJob(
      id: id,
      fileName: fileName,
      fileType: fileType,
      fileSizeBytes: fileSizeBytes,
      copies: copies,
      createdAt: createdAt,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
