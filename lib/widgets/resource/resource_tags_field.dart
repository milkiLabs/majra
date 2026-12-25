import 'package:majra/data/database.dart';
import 'package:material_ui/material_ui.dart';

/// Merges [additions] into [existing], trimming whitespace and deduplicating
/// case-insensitively while preserving the first occurrence's casing.
List<String> mergeResourceTags(
  Iterable<String> existing,
  Iterable<String> additions,
) {
  final result = <String>[];
  final seen = <String>{};
  for (final raw in [...existing, ...additions]) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) continue;
    if (seen.add(trimmed.toLowerCase())) result.add(trimmed);
  }
  return result;
}

class ResourceTagsField extends StatefulWidget {
  const ResourceTagsField({
    super.key,
    required this.tags,
    required this.onChanged,
    this.onPendingChanged,
  });

  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  final ValueChanged<String>? onPendingChanged;

  @override
  State<ResourceTagsField> createState() => _ResourceTagsFieldState();
}

class _ResourceTagsFieldState extends State<ResourceTagsField> {
  late final Stream<List<Tag>> _allTags = db.watchTagsMatching('');

  TextEditingController? _input;
  FocusNode? _focus;

  Iterable<Tag> _matchingTags(String text, List<Tag> tags) {
    final query = text.trim().toLowerCase();
    if (query.isEmpty) return const <Tag>[];

    return tags.where((tag) {
      final alreadySelected = widget.tags.any(
        (selected) => selected.toLowerCase() == tag.name.toLowerCase(),
      );
      return !alreadySelected && tag.name.toLowerCase().contains(query);
    });
  }

  void _onInputChanged(
    String value,
    TextEditingController controller,
    FocusNode focusNode,
  ) {
    final parts = value.split(',');
    if (parts.length == 1) {
      widget.onPendingChanged?.call(value);
      return;
    }

    final unfinishedText = parts.removeLast();
    widget.onChanged(mergeResourceTags(widget.tags, parts));

    controller.value = TextEditingValue(
      text: unfinishedText,
      selection: TextSelection.collapsed(offset: unfinishedText.length),
    );
    widget.onPendingChanged?.call(unfinishedText);
    focusNode.requestFocus();
  }

  void _commit(
    String value,
    TextEditingController controller,
    FocusNode focusNode,
  ) {
    widget.onChanged(mergeResourceTags(widget.tags, [value]));
    controller.clear();
    widget.onPendingChanged?.call('');
    focusNode.requestFocus();
  }

  void _selectExisting(Tag tag) {
    final controller = _input;
    final focusNode = _focus;
    if (controller == null || focusNode == null) return;
    _commit(tag.name, controller, focusNode);
  }

  void _remove(String name) {
    widget.onChanged(
      widget.tags
          .where((tag) => tag.toLowerCase() != name.toLowerCase())
          .toList(),
    );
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
            if (widget.tags.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final tag in widget.tags)
                    InputChip(label: Text(tag), onDeleted: () => _remove(tag)),
                ],
              ),
              const SizedBox(height: 8),
            ],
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
                      decoration: const InputDecoration(
                        labelText: 'Tags',
                        hintText: 'Search or type a tag, then add a comma',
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
