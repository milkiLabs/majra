import 'package:lessons_tracker/data/database.dart';
import 'package:material_ui/material_ui.dart';

class ResourceTagsField extends StatefulWidget {
  const ResourceTagsField({super.key, this.resourceId});

  final int? resourceId;

  @override
  ResourceTagsFieldState createState() => ResourceTagsFieldState();
}

class ResourceTagsFieldState extends State<ResourceTagsField> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _selected = <String>[];

  String _query = '';
  String? _loadError;
  late final Future<void> _initialTags;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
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
    if (loadError != null) {
      throw StateError(loadError);
    }

    _add(_input.text);
    await db.setResourceTags(resourceId, List<String>.of(_selected));
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  void _add(String rawName) {
    final name = rawName.trim();
    if (name.isEmpty) return;

    final alreadySelected = _selected.any(
      (tag) => tag.toLowerCase() == name.toLowerCase(),
    );
    if (!alreadySelected) _selected.add(name);
  }

  void _onInputChanged(String value) {
    final parts = value.split(',');
    if (parts.length == 1) {
      setState(() => _query = value.trim());
      return;
    }

    final unfinishedText = parts.removeLast();
    setState(() {
      for (final part in parts) {
        _add(part);
      }
      _query = unfinishedText.trim();
      _input.value = TextEditingValue(
        text: unfinishedText,
        selection: TextSelection.collapsed(offset: unfinishedText.length),
      );
    });
  }

  void _commit(String value) {
    setState(() {
      _add(value);
      _input.clear();
      _query = '';
    });
    _focus.requestFocus();
  }

  void _remove(String name) {
    setState(() {
      _selected.removeWhere((tag) => tag.toLowerCase() == name.toLowerCase());
    });
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.removeListener(_onFocusChanged);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final showSuggestions = _focus.hasFocus && _query.isNotEmpty;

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
        TextField(
          controller: _input,
          focusNode: _focus,
          decoration: InputDecoration(
            labelText: 'Tags',
            hintText: 'Search or type a tag, then add a comma',
            errorText: _loadError,
          ),
          onChanged: _onInputChanged,
          onSubmitted: _commit,
        ),
        if (showSuggestions)
          StreamBuilder<List<Tag>>(
            stream: db.watchTagsMatching(_query),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: LinearProgressIndicator(),
                );
              }

              final matches = snapshot.data!
                  .where(
                    (tag) => !_selected.any(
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
                    '"${_query.trim()}".',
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
                          onTap: () => _commit(tag.name),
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
}
