import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_widgets.dart';
import '../data/requests_repository.dart';
import '../domain/leave_request.dart';
import 'request_card.dart';

/// Nouvelle demande (Honoré, issue #14) : type, dates, motif obligatoire,
/// justificatif facultatif. Renvoie `true` à la page précédente en cas de
/// succès, pour qu'elle rafraîchisse la liste.
typedef AttachmentPicker = Future<PlatformFile?> Function();

class NewRequestPage extends StatefulWidget {
  const NewRequestPage({
    super.key,
    this.repository,
    this.initialStartDate,
    this.initialEndDate,
    this.attachmentPicker,
  });

  final RequestsRepository? repository;
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final AttachmentPicker? attachmentPicker;

  @override
  State<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends State<NewRequestPage> {
  late final RequestsRepository _repository =
      widget.repository ?? ApiRequestsRepository();
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  PlatformFile? _attachment;
  Uint8List? _attachmentBytes;
  String? _attachmentError;
  bool _pickingAttachment = false;

  RequestType _type = RequestType.leave;
  late DateTime _startDate;
  late DateTime _endDate;
  String? _dateError;
  String? _reasonError;
  String? _submitError;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _startDate = widget.initialStartDate ?? today;
    _endDate = widget.initialEndDate ?? _startDate;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: isStart ? 'Date de début' : 'Date de fin',
      cancelText: 'Annuler',
      confirmText: 'Valider',
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
      _dateError = null;
    });
  }

  Future<void> _pickAttachment() async {
    setState(() {
      _pickingAttachment = true;
      _attachmentError = null;
    });
    try {
      final picker =
          widget.attachmentPicker ??
          () => FilePicker.pickFile(
            dialogTitle: 'Choisir un justificatif',
            type: FileType.custom,
            allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
          );
      final picked = await picker();
      if (picked == null || !mounted) return;
      final extension = picked.extension?.toLowerCase();
      if (!const {'pdf', 'jpg', 'jpeg', 'png'}.contains(extension)) {
        setState(() {
          _attachmentError =
              'Format non accepté : choisissez un PDF, JPG ou PNG.';
        });
        return;
      }
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => _attachmentError = 'Le fichier choisi est vide.');
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        setState(() {
          _attachmentError = 'Fichier trop volumineux : 5 Mo maximum.';
        });
        return;
      }
      setState(() {
        _attachment = picked;
        _attachmentBytes = bytes;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _attachmentError = "Impossible de lire le fichier choisi. Réessayez.";
        });
      }
    } finally {
      if (mounted) setState(() => _pickingAttachment = false);
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes o';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} Ko';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
  }

  Future<void> _submit() async {
    final datesValid = !_endDate.isBefore(_startDate);
    final reasonValid = _reasonController.text.trim().isNotEmpty;
    setState(() {
      _dateError = datesValid
          ? null
          : 'La date de fin doit être après la date de début.';
      _reasonError = reasonValid
          ? null
          : 'Expliquez le motif en quelques mots.';
      _submitError = null;
    });
    if (!datesValid || !reasonValid) return;

    setState(() => _sending = true);
    try {
      final created = await _repository.create(
        type: _type,
        startDate: _startDate,
        endDate: _endDate,
        reason: _reasonController.text,
      );
      if (!mounted) return;
      final attachment = _attachment;
      final attachmentBytes = _attachmentBytes;
      if (attachment != null && attachmentBytes != null) {
        try {
          await _repository.uploadAttachment(
            created.id,
            fileName: attachment.name,
            bytes: attachmentBytes,
          );
        } catch (e) {
          if (!mounted) return;
          // La demande existe : on signale l'échec du justificatif
          // sans la perdre ni bloquer le retour à la liste.
          showAppSnackBar(
            context,
            "Demande envoyée, mais le justificatif n'a pas pu être joint : "
            '${toApiException(e).message}',
            error: true,
          );
          Navigator.of(context).pop(true);
          return;
        }
      }
      if (!mounted) return;
      showAppSnackBar(context, 'Demande envoyée au responsable.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final error = toApiException(e);
      final details = error.fieldErrors?.values
          .expand((messages) => messages)
          .join('\n');
      setState(() {
        _sending = false;
        _submitError = details == null || details.isEmpty
            ? error.message
            : '${error.message}\n$details';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nouvelle demande')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _FieldLabel('Type de demande'),
            for (final type in RequestType.values) ...[
              _TypeOption(
                type: type,
                selected: _type == type,
                onTap: _sending ? null : () => setState(() => _type = type),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _DateField(
                    label: 'Date de début',
                    date: _startDate,
                    onTap: _sending ? null : () => _pickDate(isStart: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DateField(
                    label: 'Date de fin',
                    date: _endDate,
                    onTap: _sending ? null : () => _pickDate(isStart: false),
                  ),
                ),
              ],
            ),
            if (_dateError != null) ...[
              const SizedBox(height: 8),
              Text(
                _dateError!,
                style: const TextStyle(color: Color(0xFFA3261D)),
              ),
            ],
            const SizedBox(height: 16),
            const _FieldLabel('Motif'),
            TextFormField(
              controller: _reasonController,
              enabled: !_sending,
              minLines: 3,
              maxLines: 5,
              onChanged: (_) {
                if (_reasonError != null) {
                  setState(() => _reasonError = null);
                }
              },
              decoration: InputDecoration(
                hintText: 'Décrivez brièvement votre demande',
                errorText: _reasonError,
              ),
            ),
            const SizedBox(height: 16),
            const _FieldLabel('Justificatif (facultatif)'),
            if (_attachment == null)
              OutlinedButton.icon(
                onPressed: _sending || _pickingAttachment
                    ? null
                    : _pickAttachment,
                icon: _pickingAttachment
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.attach_file),
                label: Text(
                  _pickingAttachment
                      ? 'Ouverture du sélecteur…'
                      : 'Choisir un justificatif',
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFCFCDC4)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.description_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _attachment!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            _formatFileSize(_attachmentBytes?.length ?? 0),
                            style: const TextStyle(
                              color: Color(0xFF5A5A52),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Retirer le justificatif',
                      onPressed: _sending
                          ? null
                          : () => setState(() {
                              _attachment = null;
                              _attachmentBytes = null;
                              _attachmentError = null;
                            }),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            const Text(
              'PDF, JPG ou PNG, 5 Mo maximum. '
              'Laissez vide pour envoyer sans justificatif.',
              style: TextStyle(color: Color(0xFF5A5A52), fontSize: 13),
            ),
            if (_attachmentError != null) ...[
              const SizedBox(height: 6),
              Text(
                _attachmentError!,
                style: const TextStyle(color: Color(0xFFA3261D)),
              ),
            ],
            if (_submitError != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBECEB),
                  border: Border.all(color: const Color(0xFFF0BDB8)),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Color(0xFF8C1F18),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _submitError!,
                        style: const TextStyle(color: Color(0xFF8C1F18)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _sending ? null : _submit,
              icon: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_outlined),
              label: Text(_sending ? 'Envoi en cours…' : 'Envoyer la demande'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: Color(0xFF2C3631),
        ),
      ),
    );
  }
}

class _TypeOption extends StatelessWidget {
  const _TypeOption({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final RequestType type;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFDCEBE4) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(
              color: selected ? AppTheme.primary : const Color(0xFFCFCDC4),
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? AppTheme.primary : const Color(0xFFA8A69C),
              ),
              const SizedBox(width: 12),
              Icon(RequestCard.iconFor(type), color: AppTheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.label,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      type.hint,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: Color(0xFF5B625E),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFCFCDC4)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    color: AppTheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      formatDateFr(date),
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
