import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/backup_history_model.dart';
import '../../../data/repositories/backup_repository.dart';
import '../../../data/repositories/report_repository.dart';
import '../../../providers/customer_provider.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/product_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/supplier_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';

class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final BackupRepository _backupRepo = BackupRepository();
  final ReportRepository _reportRepo = ReportRepository();

  List<BackupHistory> _history = [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() => _loading = true);
    final list = await _backupRepo.getBackupHistory();
    if (!mounted) return;
    setState(() {
      _history = list;
      _loading = false;
    });
  }

  Future<void> _createBackup() async {
    setState(() => _busy = true);
    try {
      final created = await _backupRepo.createBackup(backupType: 'MANUAL');
      await _loadHistory();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backup created: ${created.fileName}'),
          backgroundColor: AppColors.emerald,
          action: SnackBarAction(
            label: 'Share',
            textColor: Colors.white,
            onPressed: () => _backupRepo.shareBackupFile(created.filePath),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Backup failed: $e'),
            backgroundColor: AppColors.alertRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    final result = await FilePicker.pickFiles(type: FileType.any);
    final path = result.isEmpty ? null : result.single.path;
    if (path == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final validation = await _backupRepo.validateBackupFile(path);
      if (!mounted) return;
      if (!validation.isValid) {
        setState(() => _busy = false);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Invalid Backup File'),
            content: Text(validation.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      setState(() => _busy = false);
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'Restore Backup?',
        message:
            'Verified (${validation.tableCount} tables, ${AppFormatters.formatFileSize(validation.fileSizeBytes)}).\n\nRestoring will replace your current shop data. A safety snapshot will be saved automatically first.',
        confirmLabel: 'Restore Now',
        isDestructive: true,
      );
      if (!confirmed || !mounted) return;

      setState(() => _busy = true);
      await _backupRepo.restoreFromFile(path);
      if (!mounted) return;

      await Future.wait([
        context.read<SettingsProvider>().loadSettings(),
        context.read<DashboardProvider>().loadDashboard(),
        context.read<ProductProvider>().loadInventory(),
        context.read<CustomerProvider>().loadCustomers(),
        context.read<SupplierProvider>().loadSuppliers(),
      ]);
      await _loadHistory();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Database restored successfully!'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Restore failed: $e'),
            backgroundColor: AppColors.alertRed,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportCsv(String type) async {
    setState(() => _busy = true);
    try {
      final now = DateTime.now();
      late String csv;
      late String fileName;
      if (type == 'SALES') {
        csv = await _reportRepo.exportSalesCsv(DateTime(2020), now);
        fileName = 'all_sales.csv';
      } else if (type == 'STOCK') {
        csv = await _reportRepo.exportStockCsv();
        fileName = 'stock_inventory.csv';
      } else {
        csv = await _reportRepo.exportCustomersCsv();
        fileName = 'customers_udhaar.csv';
      }
      final file = await _reportRepo.saveCsvToExportsFolder(fileName, csv);
      await Share.shareXFiles([XFile(file.path)], subject: fileName);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsProvider = context.watch<SettingsProvider>();
    final settings = settingsProvider.settings;
    final lastBackup = _history.isNotEmpty ? _history.first : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                // Top Visual Banner
                Container(
                  height: 112,
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppColors.emeraldSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.verified_user_outlined,
                          color: AppColors.emerald,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: AppColors.primaryNavy,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Icon(
                          Icons.backup_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Last Backup Summary Card
                AppCard(
                  child: Column(
                    children: [
                      _infoTile(
                        Icons.schedule_outlined,
                        'Last Backup',
                        lastBackup != null
                            ? AppFormatters.formatDateTime(
                                lastBackup.createdAt,
                                datePattern: settings.dateFormat,
                              )
                            : 'Never backed up',
                      ),
                      const Divider(height: 16),
                      _infoTile(
                        Icons.sd_storage_outlined,
                        'File Size',
                        lastBackup != null
                            ? AppFormatters.formatFileSize(
                                lastBackup.fileSizeBytes,
                              )
                            : '-',
                      ),
                      const Divider(height: 16),
                      _infoTile(
                        Icons.phone_android_outlined,
                        'Location',
                        'This Device (Internal)',
                      ),
                      const Divider(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Auto Backup',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                'Daily local backup on launch',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          Switch(
                            value: settings.autoBackupEnabled,
                            onChanged: (v) =>
                                settingsProvider.toggleAutoBackup(v),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                ElevatedButton.icon(
                  onPressed: _busy ? null : _createBackup,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.backup_outlined),
                  label: const Text('Create Backup Now'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _restoreBackup,
                  icon: const Icon(Icons.restore_outlined),
                  label: const Text('Restore from Backup'),
                ),
                const SizedBox(height: 16),

                Text(
                  'Export Data',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(
                          Icons.description_outlined,
                          color: AppColors.primaryNavy,
                        ),
                        title: const Text('Export Sales (CSV)'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _busy ? null : () => _exportCsv('SALES'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.primaryNavy,
                        ),
                        title: const Text('Export Stock (CSV)'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _busy ? null : () => _exportCsv('STOCK'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.people_outline,
                          color: AppColors.primaryNavy,
                        ),
                        title: const Text('Export Customers (CSV)'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _busy ? null : () => _exportCsv('CUSTOMERS'),
                      ),
                    ],
                  ),
                ),

                if (_history.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Backup History',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  ..._history
                      .take(8)
                      .map(
                        (b) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.folder_zip_outlined,
                                  color: AppColors.emerald,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        b.fileName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleSmall,
                                      ),
                                      Text(
                                        '${b.backupType} • ${AppFormatters.formatFileSize(b.fileSizeBytes)} • ${AppFormatters.formatDateTime(b.createdAt, datePattern: settings.dateFormat)}',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.share_outlined),
                                  onPressed: () =>
                                      _backupRepo.shareBackupFile(b.filePath),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                ],
                const SizedBox(height: 14),

                // Warning Footer
                AppCard(
                  color: AppColors.warningAmberSoft,
                  borderColor: AppColors.warningAmber.withValues(alpha: 0.4),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.warningAmberDark,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Your data is stored only on this device. Please create regular backups to keep it safe.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _infoTile(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 19, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              Text(value, style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
        ),
      ],
    );
  }
}
