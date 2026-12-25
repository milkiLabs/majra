import 'package:material_ui/material_ui.dart';

class ResourceRatingEditor extends StatelessWidget {
  const ResourceRatingEditor({
    super.key,
    required this.rating,
    required this.onChanged,
  });

  final int? rating;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.tertiary;
    return Row(
      children: [
        for (var star = 1; star <= 5; star++)
          IconButton(
            tooltip: 'Rate $star out of 5',
            onPressed: () => onChanged(star),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: Icon(
              star <= (rating ?? 0) ? Icons.star : Icons.star_border,
              color: color,
              size: 20,
            ),
          ),
        if (rating != null)
          IconButton(
            tooltip: 'Remove rating',
            onPressed: () => onChanged(null),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.close, size: 18),
          ),
        const SizedBox(width: 8),
        Text(rating == null ? 'Not rated' : '$rating / 5'),
      ],
    );
  }
}
