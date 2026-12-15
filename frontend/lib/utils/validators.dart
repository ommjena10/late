final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
final _phonePattern = RegExp(r'^\+?\d{10,13}$');

/// True for a plausible email address, or a phone number of 10 to 13 digits.
bool isValidContact(String value) {
  final v = value.trim();
  return _emailPattern.hasMatch(v) || _phonePattern.hasMatch(v.replaceAll(' ', ''));
}
