import 'package:flutter/material.dart';

import '../../common/api_config.dart';
import '../../shared/presentation/app_theme.dart';
import '../data/sensor_service.dart';
import '../domain/sensor.dart';
import '../domain/sensor_qr.dart';
import 'qr_scan_page.dart';

/// Formulario para registrar un sensor (escaneando su QR o a mano) o editar uno existente.
class SensorFormPage extends StatefulWidget {
  final int zoneId;
  final Sensor? sensor;

  const SensorFormPage({required this.zoneId, this.sensor, super.key});

  @override
  State<SensorFormPage> createState() => _SensorFormPageState();
}

class _SensorFormPageState extends State<SensorFormPage> {
  static const _types = {'Gas': 'Gas', 'Temperature': 'Temperatura', 'MultiSensor': 'Multisensor (gas y temperatura)'};

  final _service = SensorService();
  final _formKey = GlobalKey<FormState>();
  late final _codeController = TextEditingController(text: widget.sensor?.code ?? '');
  late final _nameController = TextEditingController(text: widget.sensor?.name ?? '');
  late final _locationController = TextEditingController(text: widget.sensor?.locationDetail ?? '');
  late String _type = _types.containsKey(widget.sensor?.type) ? widget.sensor!.type : 'Gas';

  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.sensor != null;

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _scanQr() async {
    final raw = await Navigator.push<String>(context, MaterialPageRoute(builder: (_) => const QrScanPage()));
    if (raw == null) return;
    final qr = SensorQr.parse(raw);
    if (qr == null) {
      setState(() => _error = 'El QR no es de un sensor SmartGas.');
      return;
    }
    setState(() {
      _error = null;
      _codeController.text = qr.code;
      if (qr.name != null && qr.name!.isNotEmpty) _nameController.text = qr.name!;
      final type = _types.keys.where((t) => t.toLowerCase() == (qr.type ?? '').toLowerCase()).firstOrNull;
      if (type != null) _type = type;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final code = _codeController.text.trim();
      final name = _nameController.text.trim();
      final location = _locationController.text.trim();
      final sensor = _isEditing
          ? await _service.updateSensor(widget.sensor!.id, code: code, name: name, type: _type, locationDetail: location)
          : await _service.createSensor(zoneId: widget.zoneId, code: code, name: name, type: _type, locationDetail: location);
      if (!mounted) return;
      Navigator.pop(context, sensor);
    } on ApiException catch (e) {
      setState(() => _error = e.statusCode == 409
          ? 'Ese código ya está registrado o tu plan no permite más sensores.'
          : 'No se pudo guardar el sensor (${e.statusCode}).');
    } catch (_) {
      setState(() => _error = 'No se pudo conectar con el servidor.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(10));

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Editar sensor' : 'Agregar sensor')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (!_isEditing) ...[
              Card(
                child: ListTile(
                  leading: const Icon(Icons.qr_code_scanner, color: AppColors.blue),
                  title: const Text('Escanear el QR del sensor'),
                  subtitle: const Text('Completa el código, el tipo y el nombre automáticamente'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _scanQr,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('o ingresa los datos a mano', textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
              ),
            ],
            TextFormField(
              controller: _codeController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: 'Código del sensor', hintText: 'GLP-CK-01', border: border),
              validator: (value) => (value ?? '').trim().isEmpty ? 'Ingresa el código' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: 'Nombre', hintText: 'Sensor junto a la cocina', border: border),
              validator: (value) => (value ?? '').trim().isEmpty ? 'Ingresa un nombre' : null,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: InputDecoration(labelText: 'Tipo', border: border),
              items: _types.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: (value) => setState(() => _type = value ?? _type),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _locationController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Ubicación exacta',
                hintText: 'Pared del fondo, a 30 cm del piso',
                border: border,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: const TextStyle(color: AppColors.red)),
              ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(_isEditing ? 'Guardar cambios' : 'Registrar sensor'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
