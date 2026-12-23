import 'package:lessons_tracker/database.dart';
import 'package:material_ui/material_ui.dart';

Future<void> showSubjectDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _SubjectDialog(),
  );
}

/// Pass [subjectId] to skip the subject picker.
Future<void> showResourceDialog(BuildContext context, {int? subjectId}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ResourceDialog(subjectId: subjectId),
  );
}

String? _required(String? value) {
  return value == null || value.trim().isEmpty ? 'Required' : null;
}

String? _optionalUrl(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;

  final uri = Uri.tryParse(text);
  final valid =
      uri != null &&
      (uri.isScheme('http') || uri.isScheme('https')) &&
      uri.host.isNotEmpty;
  return valid ? null : 'Enter a full http(s) URL';
}

/// Shared shell: validation, busy state, error message and actions.
class _FormDialog extends StatefulWidget {
  const _FormDialog({
    required this.title,
    required this.onSave,
    required this.fields,
  });

  final String title;
  final Future<void> Function() onSave;
  final List<Widget> Function(VoidCallback submit) fields;

  @override
  State<_FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<_FormDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _saving = false;
  String? _error;

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.onSave();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(widget.title),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            // Keeps the first floating label from being clipped.
            padding: const EdgeInsets.only(top: 8),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  ...widget.fields(_submit),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _SubjectDialog extends StatefulWidget {
  const _SubjectDialog();

  @override
  State<_SubjectDialog> createState() => _SubjectDialogState();
}

class _SubjectDialogState extends State<_SubjectDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _FormDialog(
      title: 'New subject',
      onSave: () => db.addSubject(_name.text.trim()),
      fields: (submit) => [
        TextFormField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
          validator: _required,
          onFieldSubmitted: (_) => submit(),
        ),
      ],
    );
  }
}

class _ResourceDialog extends StatefulWidget {
  const _ResourceDialog({this.subjectId});

  final int? subjectId;

  @override
  State<_ResourceDialog> createState() => _ResourceDialogState();
}

class _ResourceDialogState extends State<_ResourceDialog> {
  final _title = TextEditingController();
  final _url = TextEditingController();
  late final _subjects = db.watchSubjects();
  late int? _subjectId = widget.subjectId;
  ResourceType _type = ResourceType.video;
  ResourceStatus _status = ResourceStatus.later;

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() {
    return db.addResource(
      ResourcesCompanion.insert(
        subjectId: _subjectId!,
        title: _title.text.trim(),
        url: _url.text.trim(),
        type: _type,
        status: _status,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _FormDialog(
      title: 'New resource',
      onSave: _save,
      fields: (submit) => [
        TextFormField(
          controller: _title,
          autofocus: true,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(labelText: 'Title'),
          validator: _required,
        ),
        TextFormField(
          controller: _url,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'URL (optional)'),
          validator: _optionalUrl,
          onFieldSubmitted: (_) => submit(),
        ),
        if (widget.subjectId == null)
          StreamBuilder<List<Subject>>(
            stream: _subjects,
            builder: (context, snapshot) {
              final subjects = snapshot.data ?? [];
              return DropdownButtonFormField<int>(
                initialValue: _subjectId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Subject',
                  helperText: snapshot.hasData && subjects.isEmpty
                      ? 'Create a subject in Library first'
                      : null,
                ),
                items: [
                  for (final subject in subjects)
                    DropdownMenuItem(
                      value: subject.id,
                      child: Text(
                        subject.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => _subjectId = value,
                validator: (value) => value == null ? 'Required' : null,
              );
            },
          ),
        DropdownButtonFormField<ResourceType>(
          initialValue: _type,
          decoration: const InputDecoration(labelText: 'Type'),
          items: [
            for (final type in ResourceType.values)
              DropdownMenuItem(value: type, child: Text(type.label)),
          ],
          onChanged: (value) => _type = value!,
        ),
        DropdownButtonFormField<ResourceStatus>(
          initialValue: _status,
          decoration: const InputDecoration(labelText: 'Status'),
          items: [
            for (final status in ResourceStatus.values)
              DropdownMenuItem(value: status, child: Text(status.label)),
          ],
          onChanged: (value) => _status = value!,
        ),
      ],
    );
  }
}
