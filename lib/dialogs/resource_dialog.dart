import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:lessons_tracker/data/database.dart';
import 'package:lessons_tracker/dialogs/form_dialog.dart';
import 'package:lessons_tracker/services/image_store.dart';
import 'package:lessons_tracker/services/link_info.dart';
import 'package:lessons_tracker/services/title_search.dart';
import 'package:material_ui/material_ui.dart';

/// Pass [subjectId] to skip the subject picker. Pass [resource] to edit.
Future<void> showResourceDialog(
  BuildContext context, {
  int? subjectId,
  Resource? resource,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ResourceDialog(subjectId: subjectId, resource: resource),
  );
}

class _ResourceDialog extends StatefulWidget {
  const _ResourceDialog({this.subjectId, this.resource});

  final int? subjectId;
  final Resource? resource;

  @override
  State<_ResourceDialog> createState() => _ResourceDialogState();
}

class _ResourceDialogState extends State<_ResourceDialog> {
  late final TextEditingController _title;
  late final TextEditingController _url;
  late final TextEditingController _notes;
  late final _subjects = db.watchSubjects();

  late int? _subjectId = widget.resource?.subjectId ?? widget.subjectId;
  late ResourceType _type = widget.resource?.type ?? ResourceType.video;
  late ResourceStatus _status = widget.resource?.status ?? ResourceStatus.later;
  late int? _rating = widget.resource?.rating;

  bool _detecting = false;
  bool _searchingTitle = false;
  late bool _typeChosen = widget.resource != null;
  String? _urlDetectError;
  String? _titleSearchError;
  String? _autoTitle;
  late String? _imageUrl = widget.resource?.imageUrl;

  final _tagInput = TextEditingController();
  final _tagFocus = FocusNode();
  final List<String> _selectedTags = [];
  String _tagQuery = '';
  late final Future<void> _tagsReady;

  @override
  void initState() {
    super.initState();
    final resource = widget.resource;
    _title = TextEditingController(text: resource?.title ?? '');
    _url = TextEditingController(text: resource?.url ?? '');
    _notes = TextEditingController(text: resource?.notes ?? '');
    _tagFocus.addListener(_tagFocusChanged);
    _tagsReady = _loadResourceTags();
  }

  Future<void> _loadResourceTags() async {
    final resourceId = widget.resource?.id;
    if (resourceId == null) return;

    final names = await db.getTagNamesForResource(resourceId);
    if (!mounted) return;

    setState(() {
      for (final name in names) {
        _addTag(name);
      }
    });
  }

  void _tagFocusChanged() {
    if (mounted) setState(() {});
  }

  void _addTag(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return;

    final alreadySelected = _selectedTags.any(
      (tag) => tag.toLowerCase() == name.toLowerCase(),
    );
    if (!alreadySelected) _selectedTags.add(name);
  }

  void _onTagInputChanged(String value) {
    final parts = value.split(',');
    if (parts.length == 1) {
      setState(() => _tagQuery = value.trim());
      return;
    }

    final unfinishedText = parts.removeLast();

    setState(() {
      for (final part in parts) {
        _addTag(part);
      }

      _tagQuery = unfinishedText.trim();
      _tagInput.value = TextEditingValue(
        text: unfinishedText,
        selection: TextSelection.collapsed(offset: unfinishedText.length),
      );
    });
  }

  void _commitTag(String rawName) {
    setState(() {
      _addTag(rawName);
      _tagInput.clear();
      _tagQuery = '';
    });

    _tagFocus.requestFocus();
  }

  void _removeTag(String name) {
    setState(() {
      _selectedTags.removeWhere(
        (tag) => tag.toLowerCase() == name.toLowerCase(),
      );
    });
  }

  Widget _buildTagPicker() {
    final showSuggestions = _tagFocus.hasFocus && _tagQuery.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_selectedTags.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final tag in _selectedTags)
                InputChip(label: Text(tag), onDeleted: () => _removeTag(tag)),
            ],
          ),
        TextField(
          controller: _tagInput,
          focusNode: _tagFocus,
          decoration: const InputDecoration(
            labelText: 'Tags',
            hintText: 'Search or type a tag, then add a comma',
          ),
          onChanged: _onTagInputChanged,
          onSubmitted: _commitTag,
        ),
        if (showSuggestions)
          StreamBuilder<List<Tag>>(
            stream: db.watchTagsMatching(_tagQuery),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: LinearProgressIndicator(),
                );
              }

              final matches = snapshot.data!
                  .where(
                    (tag) => !_selectedTags.any(
                      (selected) =>
                          selected.toLowerCase() == tag.name.toLowerCase(),
                    ),
                  )
                  .toList();

              if (matches.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'No matching tags. Press comma or Enter to add '
                    '"${_tagQuery.trim()}".',
                  ),
                );
              }

              return Card(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: ListView(
                    shrinkWrap: true,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final tag in matches)
                        ListTile(
                          dense: true,
                          title: Text(tag.name),
                          onTap: () => _commitTag(tag.name),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  void _onUrlChanged(String value) {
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

    if (_detecting || _searchingTitle) return;

    if (text.isEmpty || optionalHttpUrl(text) != null) {
      setState(() => _urlDetectError = 'Enter a full http(s) URL');
      return;
    }

    setState(() {
      _urlDetectError = null;
      _detecting = true;
    });

    try {
      final info = await detectLink(Uri.parse(text));

      if (!mounted || text != _url.text.trim() || info == null) return;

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

  Future<void> _save() async {
    await _tagsReady;
    _addTag(_tagInput.text);
    final selectedTags = List<String>.of(_selectedTags);

    final imageUrl = _imageUrl;
    final noteText = _notes.text.trim();
    final notes = noteText.isEmpty ? null : noteText;
    final existing = widget.resource;

    if (existing == null) {
      final id = await db.addResource(
        ResourcesCompanion.insert(
          subjectId: _subjectId!,
          title: _title.text.trim(),
          url: _url.text.trim(),
          imageUrl: Value(imageUrl),
          notes: Value(notes),
          rating: Value(_rating),
          type: _type,
          status: _status,
        ),
      );
      await db.setResourceTags(id, selectedTags);

      // Saving shouldn't wait for the image download.
      if (imageUrl != null) unawaited(resourceImage(id, imageUrl));
      return;
    }

    await db.updateResource(
      existing.copyWith(
        subjectId: _subjectId!,
        title: _title.text.trim(),
        url: _url.text.trim(),
        imageUrl: Value(imageUrl),
        notes: Value(notes),
        rating: Value(_rating),
        type: _type,
        status: _status,
      ),
    );
    await db.setResourceTags(existing.id, selectedTags);

    if (imageUrl != existing.imageUrl) {
      await deleteResourceImage(existing.id);
      if (imageUrl != null) unawaited(resourceImage(existing.id, imageUrl));
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    _notes.dispose();
    _tagInput.dispose();
    _tagFocus.removeListener(_tagFocusChanged);
    _tagFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: widget.resource == null ? 'New resource' : 'Edit resource',
      onSave: _save,
      fields: (submit) => [
        TextFormField(
          controller: _url,
          autofocus: widget.resource == null,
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
                  : const Icon(Icons.auto_fix_high),
            ),
          ),
          validator: optionalHttpUrl,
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
                  : const Icon(Icons.auto_fix_high),
            ),
          ),
          validator: requiredField,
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
        DropdownButtonFormField<int?>(
          initialValue: _rating,
          decoration: const InputDecoration(labelText: 'Rating'),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('Not rated')),
            for (var rating = 1; rating <= 5; rating++)
              DropdownMenuItem<int?>(
                value: rating,
                child: Text('$rating / 5 stars'),
              ),
          ],
          onChanged: (value) => _rating = value,
        ),
        TextFormField(
          controller: _notes,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'Notes (optional)',
            alignLabelWithHint: true,
          ),
        ),
        _buildTagPicker(),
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
