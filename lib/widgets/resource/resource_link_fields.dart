import 'package:majra/data/database.dart';
import 'package:majra/forms/validators.dart';
import 'package:majra/services/link_info.dart';
import 'package:majra/services/title_search.dart';
import 'package:material_ui/material_ui.dart';

typedef ResourceLinkData = ({String title, String url, String? imageUrl});

class ResourceLinkFields extends StatefulWidget {
  const ResourceLinkFields({
    super.key,
    required this.initialResource,
    required this.type,
    required this.onChanged,
    required this.onDetectedType,
    required this.onSubmit,
  });

  final Resource? initialResource;
  final ResourceType type;
  final ValueChanged<ResourceLinkData> onChanged;
  final ValueChanged<ResourceType> onDetectedType;
  final VoidCallback onSubmit;

  @override
  State<ResourceLinkFields> createState() => _ResourceLinkFieldsState();
}

class _ResourceLinkFieldsState extends State<ResourceLinkFields> {
  late final TextEditingController _title;
  late final TextEditingController _url;
  late String? _imageUrl;

  bool _detecting = false;
  bool _searchingTitle = false;
  String? _urlError;
  String? _titleError;
  String? _autoTitle;

  @override
  void initState() {
    super.initState();
    final resource = widget.initialResource;
    _title = TextEditingController(text: resource?.title ?? '');
    _url = TextEditingController(text: resource?.url ?? '');
    _imageUrl = resource?.imageUrl;
  }

  void _publish() {
    widget.onChanged((title: _title.text, url: _url.text, imageUrl: _imageUrl));
  }

  void _onUrlChanged(String value) {
    setState(() {
      _urlError = null;
      _imageUrl = null;
      _autoTitle = null;
      _detecting = false;
    });
    _publish();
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
    final requestedType = widget.type;
    if (_searchingTitle || _detecting) return;

    if (query.isEmpty) {
      setState(() => _titleError = 'Enter a title to search');
      return;
    }

    setState(() {
      _titleError = null;
      _searchingTitle = true;
    });

    try {
      final candidates = await searchResourcesByTitle(
        title: query,
        type: requestedType,
      );

      if (!mounted ||
          query != _title.text.trim() ||
          requestedType != widget.type) {
        return;
      }
      if (candidates.isEmpty) {
        setState(() => _titleError = 'No matching resources found');
        return;
      }

      final selected = candidates.length == 1
          ? candidates.single
          : await _chooseCandidate(candidates);

      if (!mounted ||
          selected == null ||
          query != _title.text.trim() ||
          requestedType != widget.type) {
        return;
      }

      setState(() {
        _url.text = selected.url.toString();
        _title.text = selected.title;
        _autoTitle = selected.title;
        _imageUrl = selected.imageUrl;
        _urlError = null;
        _titleError = null;
      });
      _publish();
    } on TitleSearchException catch (error) {
      if (mounted) setState(() => _titleError = error.message);
    } catch (_) {
      if (mounted) setState(() => _titleError = 'Could not search right now');
    } finally {
      if (mounted) setState(() => _searchingTitle = false);
    }
  }

  Future<void> _detect() async {
    final text = _url.text.trim();
    if (_detecting || _searchingTitle) return;

    if (text.isEmpty || optionalHttpUrl(text) != null) {
      setState(() => _urlError = 'Enter a full http(s) URL');
      return;
    }

    setState(() {
      _urlError = null;
      _detecting = true;
    });

    try {
      final info = await detectLink(Uri.parse(text));
      if (!mounted || text != _url.text.trim() || info == null) return;

      setState(() {
        _imageUrl = info.imageUrl;
        final title = info.title;
        if (title != null &&
            (_title.text.isEmpty || _title.text == _autoTitle)) {
          _title.text = _autoTitle = title;
        }
      });
      widget.onDetectedType(info.type);
      _publish();
    } catch (_) {
      if (mounted) {
        setState(() => _urlError = 'Could not detect link information');
      }
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        TextFormField(
          controller: _title,
          autofocus: widget.initialResource == null,
          decoration: InputDecoration(
            labelText: 'Title',
            errorText: _titleError,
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
            if (_titleError != null) {
              setState(() => _titleError = null);
            }
            _publish();
          },
          onFieldSubmitted: (_) => widget.onSubmit(),
        ),
        TextFormField(
          controller: _url,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'URL (optional)',
            errorText: _urlError,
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
