String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Enter your email.';
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
    return 'Enter a valid email.';
  }
  return null;
}

String? validateRegistrationPassword(String? value) {
  final password = value ?? '';
  if (password.length < 12) return 'Use at least 12 characters.';
  if (password.length > 128) return 'Use no more than 128 characters.';
  if (!RegExp(r'[a-z]').hasMatch(password)) return 'Add a lowercase letter.';
  if (!RegExp(r'[A-Z]').hasMatch(password)) return 'Add an uppercase letter.';
  if (!RegExp(r'[0-9]').hasMatch(password)) return 'Add a number.';
  if (!RegExp(r'[^A-Za-z0-9\s]').hasMatch(password)) {
    return 'Add a symbol.';
  }
  if (RegExp(r'\s').hasMatch(password)) return 'Do not use spaces.';
  return null;
}
