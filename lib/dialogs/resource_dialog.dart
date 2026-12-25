import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:majra/data/database.dart';
import 'package:majra/dialogs/form_dialog.dart';
import 'package:majra/dialogs/resource_tags_field.dart';
import 'package:majra/forms/validators.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/resource_link_fields.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swipeable_page_route/swipeable_page_route.dart';

/// Pass [subjectId] to skip the subject picker. Pass [resource] to edit.
Future<void> showResourceDialog(
  BuildContext context, {
  int? subjectId,
  Resource? resource,
}) async {
  if (resource == null) {
    await Navigator.of(context, rootNavigator: true).push<void>(
      SwipeablePageRoute<void>(
        builder: (_) => _ResourceEditor(subjectId: subjectId, fullPage: true),
      ),
    );
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (_) => _ResourceEditor(subjectId: subjectId, resource: resource),
  );
}

class _ResourceEditor extends StatefulWidget {
  const _ResourceEditor({this.subjectId, this.resource, this.fullPage = false});

  final int? subjectId;
  final Resource? resource;
  final bool fullPage;

  @override
  State<_ResourceEditor> createState() => _ResourceEditorState();
}

class _ResourceEditorState extends State<_ResourceEditor> {
  late final TextEditingController _notes;
  late final Stream<List<Subject>> _subjects;
  final _tagsKey = GlobalKey<ResourceTagsFieldState>();

  late int? _subjectId;
  late ResourceType _type;
  late ResourceStatus _status;
  late int? _rating;
  late bool _typeChosen;
  late ResourceLinkData _link;

  @override
  void initState() {
    super.initState();
    final resource = widget.resource;

    _notes = TextEditingController(text: resource?.notes ?? '');
    _subjects = db.watchSubjects();
    _subjectId = resource?.subjectId ?? widget.subjectId;
    _type = resource?.type ?? ResourceType.video;
    _status = resource?.status ?? ResourceStatus.later;
    _rating = resource?.rating;
    _typeChosen = resource != null;
    _link = (
      title: resource?.title ?? '',
      url: resource?.url ?? '',
      imageUrl: resource?.imageUrl,
    );
  }

  Future<void> _save() async {
    final tagField = _tagsKey.currentState;
    if (tagField == null) {
      throw StateError('The resource tags field is unavailable.');
    }

    final noteText = _notes.text.trim();
    final notes = noteText.isEmpty ? null : noteText;
    final existing = widget.resource;
    final imageUrl = _link.imageUrl;

    if (existing == null) {
      final id = await db.addResource(
        ResourcesCompanion.insert(
          subjectId: _subjectId!,
          title: _link.title.trim(),
          url: _link.url.trim(),
          imageUrl: Value(imageUrl),
          notes: Value(notes),
          rating: Value(_rating),
          type: _type,
          status: _status,
        ),
      );
      await tagField.saveForResource(id);

      if (imageUrl != null) unawaited(resourceImage(id, imageUrl));
      return;
    }

    await db.updateResource(
      existing.copyWith(
        subjectId: _subjectId!,
        title: _link.title.trim(),
        url: _link.url.trim(),
        imageUrl: Value(imageUrl),
        notes: Value(notes),
        rating: Value(_rating),
        type: _type,
        status: _status,
      ),
    );
    await tagField.saveForResource(existing.id);

    if (imageUrl != existing.imageUrl) {
      await deleteResourceImage(existing.id);
      if (imageUrl != null) unawaited(resourceImage(existing.id, imageUrl));
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormDialog(
      title: widget.resource == null ? 'New resource' : 'Edit resource',
      fullPage: widget.fullPage,
      onSave: _save,
      fields: (submit) => [
        ResourceLinkFields(
          initialResource: widget.resource,
          type: _type,
          onChanged: (value) => _link = value,
          onDetectedType: (type) {
            if (!_typeChosen) setState(() => _type = type);
          },
          onSubmit: submit,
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
        ResourceTagsField(key: _tagsKey, resourceId: widget.resource?.id),
      ],
    );
  }
}
