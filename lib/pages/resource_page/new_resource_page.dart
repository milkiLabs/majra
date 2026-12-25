import 'package:drift/drift.dart' show Value;
import 'package:majra/data/database.dart';
import 'package:majra/services/image_store.dart';
import 'package:majra/widgets/resource/resource_classification_fields.dart';
import 'package:majra/widgets/resource/resource_link_fields.dart';
import 'package:majra/widgets/resource/resource_rating_editor.dart';
import 'package:majra/widgets/resource/resource_status_menu.dart';
import 'package:majra/widgets/resource/resource_tags_field.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swipeable_page_route/swipeable_page_route.dart';

/// Opens the new-resource screen. Pass [subjectId] to skip the subject picker.
Future<void> openNewResourcePage(BuildContext context, {int? subjectId}) {
  return Navigator.of(context, rootNavigator: true).push<void>(
    SwipeablePageRoute<void>(
      builder: (_) => NewResourcePage(subjectId: subjectId),
    ),
  );
}

class NewResourcePage extends StatefulWidget {
  const NewResourcePage({super.key, this.subjectId});

  final int? subjectId;

  @override
  State<NewResourcePage> createState() => _NewResourcePageState();
}

class _NewResourcePageState extends State<NewResourcePage> {
  final _formKey = GlobalKey<FormState>();
  final _notes = TextEditingController();

  late int? _subjectId = widget.subjectId;
  ResourceType _type = ResourceType.video;
  ResourceStatus _status = ResourceStatus.later;
  int? _rating;
  bool _typeChosen = false;
  ResourceLinkData _link = (title: '', url: '', imageUrl: null);
  List<String> _tags = const [];
  String _pendingTag = '';

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final noteText = _notes.text.trim();
      final notes = noteText.isEmpty ? null : noteText;
      final imageUrl = _link.imageUrl;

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

      final tagsToSave = mergeResourceTags(_tags, [_pendingTag]);
      if (tagsToSave.isNotEmpty) {
        await db.setResourceTags(id, tagsToSave);
      }
      await syncResourceImage(id, previousUrl: null, nextUrl: imageUrl);

      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('New resource')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        spacing: 16,
                        children: [
                          ResourceLinkFields(
                            initialResource: null,
                            type: _type,
                            onChanged: (value) => _link = value,
                            onDetectedType: (type) {
                              if (!_typeChosen) setState(() => _type = type);
                            },
                            onSubmit: _save,
                          ),
                          if (widget.subjectId == null)
                            ResourceSubjectField(
                              selectedId: _subjectId,
                              onChanged: (value) => _subjectId = value,
                            ),
                          ResourceTypeField(
                            selectedType: _type,
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                _type = value;
                                _typeChosen = true;
                              });
                            },
                          ),
                          ResourceStatusField(
                            selectedStatus: _status,
                            onChanged: (value) {
                              if (value != null) _status = value;
                            },
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Rating', style: theme.textTheme.titleSmall),
                              const SizedBox(height: 6),
                              ResourceRatingEditor(
                                rating: _rating,
                                onChanged: (value) =>
                                    setState(() => _rating = value),
                              ),
                            ],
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
                          ResourceTagsField(
                            tags: _tags,
                            onChanged: (value) => setState(() => _tags = value),
                            onPendingChanged: (value) => _pendingTag = value,
                          ),
                          if (_error != null)
                            Text(
                              _error!,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: _saving
                                    ? null
                                    : () => Navigator.pop(context),
                                child: const Text('Cancel'),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: _saving ? null : _save,
                                child: const Text('Save'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
