String applyCertificateTextCase(String text, String textCase) {
  if (textCase == 'upper') return text.toUpperCase();
  if (textCase == 'lower') return text.toLowerCase();
  if (textCase != 'title') return text;

  return text.replaceAllMapped(
    RegExp(r'(^|[\s\-_])(\p{L})', unicode: true),
    (match) => '${match[1]}${match[2]!.toUpperCase()}',
  );
}
