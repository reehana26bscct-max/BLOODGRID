import 'package:material_ui/material_ui.dart';

import '../../core/services/health_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/health_reading.dart';
import '../widgets/app_widgets.dart';

class ReadingEntryScreen extends StatefulWidget {
  const ReadingEntryScreen({required this.type, required this.repository, super.key});
  final ReadingType type;
  final HealthRepository repository;

  @override
  State<ReadingEntryScreen> createState() => _ReadingEntryScreenState();
}

class _ReadingEntryScreenState extends State<ReadingEntryScreen> {
  final _form = GlobalKey<FormState>();
  final _primary = TextEditingController();
  final _secondary = TextEditingController();
  final _note = TextEditingController();
  late DateTime _date = DateTime.now();
  late TimeOfDay _time = TimeOfDay.now();
  late String _unit = widget.type.unit;
  bool _saving = false;

  List<String> get _units => switch (widget.type) {
    ReadingType.glucose => const ['mg/dL', 'mmol/L'],
    ReadingType.temperature => const ['°C', '°F'],
    ReadingType.weight => const ['kg', 'lb'],
    _ => [widget.type.unit],
  };

  @override
  void dispose() {
    _primary.dispose();
    _secondary.dispose();
    _note.dispose();
    super.dispose();
  }

  double? _parse(String value) => double.tryParse(value.trim());

  String? _validatePrimary(String? value) {
    final number = _parse(value ?? '');
    if (number == null || number <= 0) return 'Enter a number greater than zero.';
    final valid = switch (widget.type) {
      ReadingType.bloodPressure => number >= 50 && number <= 300,
      ReadingType.glucose => _unit == 'mmol/L' ? number <= 33.3 : number <= 600,
      ReadingType.heartRate => number >= 20 && number <= 250,
      ReadingType.spo2 => number >= 50 && number <= 100,
      ReadingType.temperature =>
        _unit == '°F' ? number >= 77 && number <= 113 : number >= 25 && number <= 45,
      ReadingType.weight => number <= 500,
    };
    return valid ? null : 'Check the value and measurement unit.';
  }

  String? _validateSecondary(String? value) {
    if (widget.type != ReadingType.bloodPressure) return null;
    final number = _parse(value ?? '');
    final systolic = _parse(_primary.text);
    if (number == null || number < 30 || number > 200) return 'Enter a valid lower number.';
    if (systolic != null && number >= systolic) return 'Diastolic should be lower than systolic.';
    return null;
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (selected != null) setState(() => _date = selected);
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(context: context, initialTime: _time);
    if (selected != null) setState(() => _time = selected);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final measuredAt = DateTime(
      _date.year, _date.month, _date.day, _time.hour, _time.minute,
    );
    final reading = HealthReading(
      id: newReadingId(),
      type: widget.type,
      value: _parse(_primary.text)!,
      secondaryValue: widget.type == ReadingType.bloodPressure ? _parse(_secondary.text) : null,
      unit: _unit,
      measuredAt: measuredAt,
      note: _note.text.trim(),
    );
    try {
      await widget.repository.saveReading(reading);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'Could not save reading: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Add ${widget.type.label.toLowerCase()}')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 28),
        children: [
          Text('Record a reading', style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Enter the value shown on your monitor. You can add a note for context.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted),
          ),
          const SizedBox(height: 24),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_units.length > 1) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _unit,
                    decoration: const InputDecoration(labelText: 'Measurement unit', prefixIcon: Icon(Icons.straighten)),
                    items: _units.map((unit) => DropdownMenuItem(value: unit, child: Text(unit))).toList(),
                    onChanged: (value) => setState(() => _unit = value!),
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _primary,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: widget.type == ReadingType.bloodPressure ? 'Systolic (top number)' : 'Reading',
                    suffixText: _unit,
                  ),
                  validator: _validatePrimary,
                  onChanged: (_) {
                    if (widget.type == ReadingType.bloodPressure) _form.currentState?.validate();
                  },
                ),
                if (widget.type == ReadingType.bloodPressure) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _secondary,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Diastolic (bottom number)', suffixText: 'mmHg'),
                    validator: _validateSecondary,
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _note,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    hintText: 'For example: before breakfast',
                    prefixIcon: Icon(Icons.edit_note_rounded),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Text('When did you take it?', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text('${_date.day}/${_date.month}/${_date.year}'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickTime,
                  icon: const Icon(Icons.access_time),
                  label: Text(_time.format(context)),
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 23, height: 23, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Save reading'),
          ),
        ],
      ),
    ),
  );
}
