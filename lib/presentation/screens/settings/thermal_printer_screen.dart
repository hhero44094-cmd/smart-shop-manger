import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/services/thermal_printer_service.dart';
import '../../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';

/// Connect the counter thermal printer: pair it once in the phone's
/// Bluetooth settings, then select it here. The app remembers it.
class ThermalPrinterScreen extends StatefulWidget {
  const ThermalPrinterScreen({super.key});

  @override
  State<ThermalPrinterScreen> createState() => _ThermalPrinterScreenState();
}

class _ThermalPrinterScreenState extends State<ThermalPrinterScreen> {
  final _service = ThermalPrinterService.instance;
  List<BluetoothInfo> _paired = [];
  String? _savedMac;
  String? _savedName;
  int _paperMm = 58;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final saved = await _service.savedPrinter();
    try {
      final paired = await _service.pairedPrinters();
      if (!mounted) return;
      setState(() {
        _paired = paired;
        _savedMac = saved.mac;
        _savedName = saved.name;
        _paperMm = saved.paperMm;
        _loading = false;
      });
    } on ThermalPrinterException catch (e) {
      if (!mounted) return;
      setState(() {
        _savedMac = saved.mac;
        _savedName = saved.name;
        _paperMm = saved.paperMm;
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _connect(BluetoothInfo printer) async {
    setState(() => _busy = true);
    try {
      await _service.connectAndSave(printer);
      if (!mounted) return;
      setState(() {
        _savedMac = printer.macAdress;
        _savedName = printer.name;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${printer.name} connect ho gaya.'),
          backgroundColor: AppColors.emerald,
        ),
      );
    } on ThermalPrinterException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _testPrint() async {
    setState(() => _busy = true);
    try {
      final shopName = context.read<SettingsProvider>().settings.shopName;
      await _service.printTest(shopName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Test parchi bhej di hai.'),
            backgroundColor: AppColors.emerald,
          ),
        );
      }
    } on ThermalPrinterException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thermal Printer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading || _busy ? null : _load,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Printer kaisay connect hoga',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  '1. Printer ON karen.\n'
                  '2. Phone ki Settings > Bluetooth mein printer ko '
                  'pair karen (ek dafa).\n'
                  '3. Yahan list mein printer par tap karen.\n'
                  '4. Test parchi nikaal kar check karen.\n'
                  'Us ke baad har sale par "Print Parchi" dabane se '
                  'parchi nikalegi. PDF bhi waisay hi rahega.',
                  style: TextStyle(color: context.secondaryText, height: 1.45),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'Parchi ki chorai:',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(width: 12),
                    ChoiceChip(
                      label: const Text('58mm'),
                      selected: _paperMm == 58,
                      onSelected: (_) async {
                        setState(() => _paperMm = 58);
                        await _service.savePaperMm(58);
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('80mm'),
                      selected: _paperMm == 80,
                      onSelected: (_) async {
                        setState(() => _paperMm = 80);
                        await _service.savePaperMm(80);
                      },
                    ),
                  ],
                ),
                if (_savedName != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.print_rounded,
                        color: AppColors.emerald,
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Selected printer: $_savedName',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _testPrint,
                    icon: const Icon(Icons.receipt_long_rounded),
                    label: const Text('Test Parchi Nikalen'),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Paired Bluetooth devices',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_error != null)
            AppCard(
              color: context.softAmber,
              child: Text(_error!, style: TextStyle(color: context.amberText)),
            )
          else if (_paired.isEmpty)
            AppCard(
              child: Text(
                'Koi paired device nahi mila. Pehle phone ki '
                'Settings > Bluetooth mein printer pair karen, '
                'phir yahan refresh karen.',
                style: TextStyle(color: context.secondaryText, height: 1.45),
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _paired.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.print_outlined,
                        color: _paired[i].macAdress == _savedMac
                            ? AppColors.emerald
                            : context.secondaryText,
                      ),
                      title: Text(_paired[i].name),
                      subtitle: Text(_paired[i].macAdress),
                      trailing: _paired[i].macAdress == _savedMac
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.emerald,
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: _busy ? null : () => _connect(_paired[i]),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
