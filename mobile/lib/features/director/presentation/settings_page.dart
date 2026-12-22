import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../attendance/domain/attendance.dart';
import '../data/director_repository.dart';

/// Paramètres de l'entreprise (Directeur) : heure d'arrivée, tolérance,
/// jours travaillés et périmètre GPS. GET/PUT /settings (déjà réels
/// côté serveur).
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.repository});

  final DirectorRepository? repository;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

const _dayLabels = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

class _SettingsPageState extends State<SettingsPage> {
  late final DirectorRepository _repository =
      widget.repository ?? ApiDirectorRepository();
  final _formKey = GlobalKey<FormState>();

  final _latitude = TextEditingController();
  final _longitude = TextEditingController();
  final _radius = TextEditingController();

  bool _loading = true;
  String? _loadError;
  bool _saving = false;

  TimeOfDay _arrival = const TimeOfDay(hour: 8, minute: 0);
  int _tolerance = 10;
  Set<int> _workingDays = {1, 2, 3, 4, 5};
  Map<String, String> _serverErrors = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _latitude.dispose();
    _longitude.dispose();
    _radius.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final settings = await _repository.settings();
      if (!mounted) return;
      setState(() {
        _apply(settings);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = toApiException(e).message;
      });
    }
  }

  void _apply(CompanySettings settings) {
    final parts = settings.expectedArrivalTime.split(':');
    _arrival = TimeOfDay(
      hour: (int.tryParse(parts.first) ?? 8).clamp(0, 23),
      minute: (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0).clamp(0, 59),
    );
    _tolerance = settings.lateToleranceMinutes.clamp(0, 60);
    _workingDays = settings.workingDays.toSet();
    _latitude.text = _formatCoordinate(settings.companyLatitude);
    _longitude.text = _formatCoordinate(settings.companyLongitude);
    _radius.text = '${settings.allowedRadiusMeters}';
  }

  String _formatCoordinate(double value) {
    var text = value.toStringAsFixed(6);
    text = text
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
    return text.isEmpty || text == '-' ? '0' : text;
  }

  double? _parseCoordinate(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  String get _arrivalText =>
      '${_arrival.hour.toString().padLeft(2, '0')}:${_arrival.minute.toString().padLeft(2, '0')}';

  Future<void> _pickArrival() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _arrival,
      helpText: "Heure d'arrivée prévue",
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked != null && mounted) setState(() => _arrival = picked);
  }

  Future<void> _save() async {
    setState(() => _serverErrors = const {});
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_workingDays.isEmpty) {
      setState(
        () => _serverErrors = {
          'working_days': 'Choisissez au moins un jour travaillé.',
        },
      );
      return;
    }
    final settings = CompanySettings(
      expectedArrivalTime: _arrivalText,
      lateToleranceMinutes: _tolerance,
      workingDays: _workingDays.toList()..sort(),
      companyLatitude: _parseCoordinate(_latitude.text)!,
      companyLongitude: _parseCoordinate(_longitude.text)!,
      allowedRadiusMeters: int.parse(_radius.text.trim()),
    );
    setState(() => _saving = true);
    try {
      final updated = await _repository.updateSettings(settings);
      if (!mounted) return;
      setState(() {
        _apply(updated);
        _saving = false;
      });
      showAppSnackBar(context, 'Paramètres enregistrés');
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      setState(() {
        _saving = false;
        _serverErrors = {
          for (final entry in (error.fieldErrors ?? const {}).entries)
            if (entry.value.isNotEmpty) entry.key: entry.value.first,
        };
      });
      _formKey.currentState?.validate();
      if (_serverErrors.isEmpty) {
        showAppSnackBar(context, error.message, error: true);
      }
    }
  }

  String? _validateLatitude(String? value) {
    if (_serverErrors['company_latitude'] != null) {
      return _serverErrors['company_latitude'];
    }
    final lat = _parseCoordinate(value ?? '');
    if (lat == null || lat < -90 || lat > 90) {
      return 'Latitude invalide (entre -90 et 90).';
    }
    return null;
  }

  String? _validateLongitude(String? value) {
    if (_serverErrors['company_longitude'] != null) {
      return _serverErrors['company_longitude'];
    }
    final lng = _parseCoordinate(value ?? '');
    if (lng == null || lng < -180 || lng > 180) {
      return 'Longitude invalide (entre -180 et 180).';
    }
    return null;
  }

  String? _validateRadius(String? value) {
    if (_serverErrors['allowed_radius_meters'] != null) {
      return _serverErrors['allowed_radius_meters'];
    }
    final radius = int.tryParse((value ?? '').trim());
    if (radius == null || radius <= 0) {
      return 'Le rayon doit être supérieur à 0 mètre.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: _loading
          ? const LoadingState(message: 'Chargement des paramètres…')
          : _loadError != null
          ? ErrorState(message: _loadError!, onRetry: _load)
          : _form(),
    );
  }

  Widget _form() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Horaires',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                InputDecorator(
                  decoration: InputDecoration(
                    labelText: "Heure d'arrivée prévue",
                    errorText: _serverErrors['expected_arrival_time'],
                  ),
                  child: InkWell(
                    onTap: _pickArrival,
                    child: Row(
                      children: [
                        const Icon(Icons.schedule_outlined),
                        const SizedBox(width: 12),
                        Text(
                          _arrivalText,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          'Modifier',
                          style: TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Tolérance de retard',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Une arrivée dans ce délai reste « À l'heure ».",
                  style: TextStyle(color: Color(0xFF5B625E), fontSize: 13),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _stepperButton(
                      icon: Icons.remove,
                      tooltip: 'Diminuer la tolérance',
                      onPressed: _tolerance <= 0
                          ? null
                          : () => setState(
                              () => _tolerance = (_tolerance - 5).clamp(0, 60),
                            ),
                    ),
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFCFCDC4)),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$_tolerance minutes',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    _stepperButton(
                      icon: Icons.add,
                      tooltip: 'Augmenter la tolérance',
                      onPressed: _tolerance >= 60
                          ? null
                          : () => setState(
                              () => _tolerance = (_tolerance + 5).clamp(0, 60),
                            ),
                    ),
                  ],
                ),
                if (_serverErrors['late_tolerance_minutes'] != null)
                  _fieldError(_serverErrors['late_tolerance_minutes']!),
                const SizedBox(height: 16),
                const Text(
                  'Jours travaillés',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var day = 1; day <= 7; day++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: day < 7 ? 6 : 0),
                          child: _dayChip(day),
                        ),
                      ),
                  ],
                ),
                if (_serverErrors['working_days'] != null)
                  _fieldError(_serverErrors['working_days']!),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Périmètre de l'entreprise",
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Les employés doivent marquer leur présence dans ce "
                  "périmètre autour de l'entreprise.",
                  style: TextStyle(color: Color(0xFF5B625E), fontSize: 13),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latitude,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Latitude',
                          hintText: '6.370300',
                        ),
                        validator: _validateLatitude,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _longitude,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Longitude',
                          hintText: '2.391200',
                        ),
                        validator: _validateLongitude,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _radius,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Rayon du périmètre (mètres)',
                    hintText: '100',
                    suffixText: 'm',
                  ),
                  validator: _validateRadius,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F3EE),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        color: AppTheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_summary())),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  String _summary() {
    final days = (_workingDays.toList()..sort())
        .map((d) => _dayLabels[d - 1])
        .join(', ');
    final radius = _radius.text.trim();
    final lat = _latitude.text.trim();
    final lng = _longitude.text.trim();
    return 'Arrivée prévue à $_arrivalText, tolérance de $_tolerance min, '
        'jours travaillés : ${days.isEmpty ? 'aucun' : days}. '
        'Périmètre : rayon de ${radius.isEmpty ? '?' : radius} m autour du '
        'point ($lat, $lng).';
  }

  Widget _stepperButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: 54,
      height: 54,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Icon(icon, semanticLabel: tooltip),
      ),
    );
  }

  Widget _dayChip(int day) {
    final selected = _workingDays.contains(day);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() {
        if (selected) {
          _workingDays.remove(day);
        } else {
          _workingDays.add(day);
        }
      }),
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppTheme.primary : Colors.white,
          border: Border.all(
            color: selected ? AppTheme.primary : const Color(0xFFCFCDC4),
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          _dayLabels[day - 1],
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : const Color(0xFF2C3631),
          ),
        ),
      ),
    );
  }

  Widget _fieldError(String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        message,
        style: const TextStyle(
          color: Color(0xFFA3261D),
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
