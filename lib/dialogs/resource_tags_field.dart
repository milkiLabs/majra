import 'package:lessons_tracker/data/database.dart';
import 'package:material_ui/material_ui.dart';

class ResourceTagsField extends StatefulWidget {
  const ResourceTagsField({super.key, this.resourceId});

  final int? resourceId;

  @override
  ResourceTagsFieldState createState() => ResourceTagsFieldState();
}

class ResourceTagsFieldState extends State<ResourceTagsField> {
  final _selected = <String>[];
  late final Stream<List<Tag>> _allTags = db.watchTagsMatching('');
  late final Future<void> _initialTags;

  TextEditingController? _input;
  FocusNode? _focus;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _initialTags = _loadInitialTags();
  }

  Future<void> _loadInitialTags() async {
    final resourceId = widget.resourceId;
    if (resourceId == null) return;

    try {
      final names = await db.getTagNamesForResource(resourceId);
      if (!mounted) return;
      setState(() {
        for (final name in names) {
          _add(name);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _loadError = 'Could not load resource tags.');
    }
  }

  Future<void> saveForResource(int resourceId) async {
    await _initialTags;
    final loadError = _loadError;
    if (loadError != null) throw StateError(loadError);

    final input = _input;
    if (input != null) _add(input.text);
    await db.setResourceTags(resourceId, List<String>.of(_selected));
  }

  Iterable<Tag> _matchingTags(String text, List<Tag> tags) {
    final query = text.trim().toLowerCase();
    if (query.isEmpty) return const <Tag>[];

    return tags.where((tag) {
      final alreadySelected = _selected.any(
        (selected) => selected.toLowerCase() == tag.name.toLowerCase(),
      );
      return !alreadySelected && tag.name.toLowerCase().contains(query);
    });
  }

  void _add(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return;

    final alreadySelected = _selected.any(
      (tag) => tag.toLowerCase() == name.toLowerCase(),
    );
    if (!alreadySelected) _selected.add(name);
  }

  void _onInputChanged(
    String value,
    TextEditingController controller,
    FocusNode focusNode,
  ) {
    final parts = value.split(',');
    if (parts.length == 1) return;

    final unfinishedText = parts.removeLast();
    setState(() {
      for (final part in parts) {
        _add(part);
      }
    });

    controller.value = TextEditingValue(
      text: unfinishedText,
      selection: TextSelection.collapsed(offset: unfinishedText.length),
    );
    focusNode.requestFocus();
  }

  void _commit(
    String value,
    TextEditingController controller,
    FocusNode focusNode,
  ) {
    setState(() => _add(value));
    controller.clear();
    focusNode.requestFocus();
  }

  void _selectExisting(Tag tag) {
    final controller = _input;
    final focusNode = _focus;
    if (controller == null || focusNode == null) return;
    _commit(tag.name, controller, focusNode);
  }

  void _remove(String name) {
    setState(() {
      _selected.removeWhere((tag) => tag.toLowerCase() == name.toLowerCase());
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Tag>>(
      stream: _allTags,
      builder: (context, snapshot) {
        final tags = snapshot.data ?? const <Tag>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selected.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final tag in _selected)
                    InputChip(label: Text(tag), onDeleted: () => _remove(tag)),
                ],
              ),
            Autocomplete<Tag>(
              displayStringForOption: (tag) => tag.name,
              optionsBuilder: (value) => _matchingTags(value.text, tags),
              onSelected: _selectExisting,
              optionsViewBuilder: (context, onSelected, options) {
                final matches = options.toList();
                final highlightedIndex = AutocompleteHighlightedOption.of(
                  context,
                );

                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxHeight: 180,
                        maxWidth: 400,
                      ),
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: matches.length,
                        itemBuilder: (context, index) => ListTile(
                          dense: true,
                          selected: index == highlightedIndex,
                          title: Text(matches[index].name),
                          onTap: () => onSelected(matches[index]),
                        ),
                      ),
                    ),
                  ),
                );
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                    _input = controller;
                    _focus = focusNode;

                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: InputDecoration(
                        labelText: 'Tags',
                        hintText: 'Search or type a tag, then add a comma',
                        errorText: _loadError,
                      ),
                      onChanged: (value) =>
                          _onInputChanged(value, controller, focusNode),
                      onSubmitted: (value) {
                        if (_matchingTags(value, tags).isEmpty) {
                          _commit(value, controller, focusNode);
                        } else {
                          onFieldSubmitted();
                        }
                      },
                    );
                  },
            ),
          ],
        );
      },
    );
  }
}
