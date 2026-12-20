class BackupHistory {
  final int? id;
  final String fileName;
  final String filePath;
  final int fileSizeBytes;
  final String backupType;
  final String status;
  final String createdAt;

  const BackupHistory({
    this.id,
    required this.fileName,
    required this.filePath,
    this.fileSizeBytes = 0,
    this.backupType = 'MANUAL',
    this.status = 'SUCCESS',
    required this.createdAt,
  });

  factory BackupHistory.fromMap(Map<String, dynamic> map) {
    return BackupHistory(
      id: map['id'] as int?,
      fileName: (map['file_name'] as String?) ?? '',
      filePath: (map['file_path'] as String?) ?? '',
      fileSizeBytes: (map['file_size_bytes'] as int?) ?? 0,
      backupType: (map['backup_type'] as String?) ?? 'MANUAL',
      status: (map['status'] as String?) ?? 'SUCCESS',
      createdAt: (map['created_at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'file_name': fileName,
      'file_path': filePath,
      'file_size_bytes': fileSizeBytes,
      'backup_type': backupType,
      'status': status,
      'created_at': createdAt,
    };
  }

  BackupHistory copyWith({
    int? id,
    String? fileName,
    String? filePath,
    int? fileSizeBytes,
    String? backupType,
    String? status,
    String? createdAt,
  }) {
    return BackupHistory(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      fileSizeBytes: fileSizeBytes ?? this.fileSizeBytes,
      backupType: backupType ?? this.backupType,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
