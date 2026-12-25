String? requiredField(String? value) {
  return value == null || value.trim().isEmpty ? 'Required' : null;
}

String? optionalHttpUrl(String? value) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return null;

  final uri = Uri.tryParse(text);
  final valid =
      uri != null &&
      (uri.isScheme('http') || uri.isScheme('https')) &&
      uri.host.isNotEmpty;
  return valid ? null : 'Enter a full http(s) URL';
}
