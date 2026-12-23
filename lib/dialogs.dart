import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:lessons_tracker/database.dart';
import 'package:lessons_tracker/image_store.dart';
import 'package:lessons_tracker/link_info.dart';
import 'package:lessons_tracker/title_search.dart';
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
  bool _searchingTitle = false;
  String? _titleSearchError;

  final _url = TextEditingController();
  final _urlFieldKey = GlobalKey<FormFieldState<String>>();
  String? _urlDetectError;
  late final _subjects = db.watchSubjects();
  late int? _subjectId = widget.subjectId;
  ResourceType _type = ResourceType.video;
  ResourceStatus _status = ResourceStatus.later;

  bool _detecting = false;
  bool _typeChosen = false;
  String? _autoTitle;
  String? _imageUrl;

  void _onUrlChanged(String value) {
    // URL changed, so the previous detection result is no longer valid.
    setState(() {
      _urlDetectError = null;
      _imageUrl = null;
      _autoTitle = null;
      _detecting = false;
    });
  }

  Future<ResourceCandidate?> _chooseCandidate(
    List<ResourceCandidate> candidates,
  ) {
    return showDialog<ResourceCandidate>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Choose a match'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final candidate in candidates)
                ListTile(
                  title: Text(candidate.title),
                  subtitle: Text(candidate.url.host),
                  onTap: () => Navigator.of(dialogContext).pop(candidate),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _searchByTitle() async {
    final query = _title.text.trim();
    final requestedType = _type;

    if (_searchingTitle || _detecting) return;

    if (query.isEmpty) {
      setState(() => _titleSearchError = 'Enter a title to search');
      return;
    }

    setState(() {
      _titleSearchError = null;
      _searchingTitle = true;
    });

    try {
      final candidates = await searchResourcesByTitle(
        title: query,
        type: requestedType,
      );

      // Ignore stale results if the user changed the title or type mid-search.
      if (!mounted || query != _title.text.trim() || requestedType != _type) {
        return;
      }

      if (candidates.isEmpty) {
        setState(() => _titleSearchError = 'No matching resources found');
        return;
      }

      final selected = candidates.length == 1
          ? candidates.single
          : await _chooseCandidate(candidates);

      if (!mounted ||
          selected == null ||
          query != _title.text.trim() ||
          requestedType != _type) {
        return;
      }

      setState(() {
        _url.text = selected.url.toString();
        _title.text = selected.title;
        _autoTitle = selected.title;
        _imageUrl = selected.imageUrl;
        _urlDetectError = null;
        _titleSearchError = null;
      });
    } on TitleSearchException catch (error) {
      if (mounted) {
        setState(() => _titleSearchError = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _titleSearchError = 'Could not search right now');
      }
    } finally {
      if (mounted) {
        setState(() => _searchingTitle = false);
      }
    }
  }

  /// Fills in what it finds without overwriting anything the user entered.
  Future<void> _detect() async {
    final text = _url.text.trim();

    if (_detecting) return;

    if (text.isEmpty || _optionalUrl(text) != null) {
      setState(() {
        _urlDetectError = 'Enter a full http(s) URL';
      });
      return;
    }

    setState(() {
      _urlDetectError = null;
      _detecting = true;
    });

    try {
      final info = await detectLink(Uri.parse(text));

      // Ignore the result if the dialog closed or URL changed.
      if (!mounted || text != _url.text.trim()) return;

      if (info == null) return;

      setState(() {
        _imageUrl = info.imageUrl;

        if (!_typeChosen) {
          _type = info.type;
        }

        final title = info.title;
        if (title != null &&
            (_title.text.isEmpty || _title.text == _autoTitle)) {
          _title.text = _autoTitle = title;
        }
      });
    } finally {
      if (mounted) {
        setState(() => _detecting = false);
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final imageUrl = _imageUrl;
    final id = await db.addResource(
      ResourcesCompanion.insert(
        subjectId: _subjectId!,
        title: _title.text.trim(),
        url: _url.text.trim(),
        imageUrl: Value(imageUrl),
        type: _type,
        status: _status,
      ),
    );
    // Not awaited: saving shouldn't wait for the download.
    if (imageUrl != null) unawaited(resourceImage(id, imageUrl));
  }

  @override
  Widget build(BuildContext context) {
    return _FormDialog(
      title: 'New resource',
      onSave: _save,
      fields: (submit) => [
        TextFormField(
          key: _urlFieldKey,
          controller: _url,
          autofocus: true,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'URL (optional)',
            errorText: _urlDetectError,
            suffixIcon: IconButton(
              tooltip: 'Detect link information',
              onPressed: (_detecting || _searchingTitle) ? null : _detect,
              icon: _detecting
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  // : const Icon(Icons.travel_explore),
                  : const Icon(Icons.auto_fix_high),
            ),
          ),
          validator: _optionalUrl,
          onChanged: _onUrlChanged,
        ),
        TextFormField(
          controller: _title,
          decoration: InputDecoration(
            labelText: 'Title',
            errorText: _titleSearchError,
            suffixIcon: IconButton(
              tooltip: 'Search using title and selected type',
              onPressed: (_searchingTitle || _detecting)
                  ? null
                  : _searchByTitle,
              icon: _searchingTitle
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search),
            ),
          ),
          validator: _required,
          onChanged: (_) {
            if (_titleSearchError != null) {
              setState(() => _titleSearchError = null);
            }
          },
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
          // A new key makes the field show a detected type.
          key: ValueKey(_type),
          initialValue: _type,
          decoration: const InputDecoration(labelText: 'Type'),
          items: [
            for (final type in ResourceType.values)
              DropdownMenuItem(value: type, child: Text(type.label)),
          ],
          onChanged: (value) {
            if (value == null) return;

            setState(() {
              _type = value;
              _typeChosen = true;
              _titleSearchError = null;
            });
          },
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
        // Kept last so that appearing doesn't disturb the fields above.
        if (_imageUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              _imageUrl!,
              height: 140,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
      ],
    );
  }
}
