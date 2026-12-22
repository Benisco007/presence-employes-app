// Validations de formulaires en français (connexion, mot de passe oublié,
// profil), fidèles aux messages de la maquette de référence.
// Chaque fonction renvoie le message d'erreur, ou null si la valeur est
// acceptée.

final _emailPattern = RegExp(r'^\S+@\S+\.\S+$');

String? validateEmail(String? value) {
  final email = value?.trim() ?? '';
  if (email.isEmpty) return 'Saisissez votre adresse e-mail.';
  if (!_emailPattern.hasMatch(email)) {
    return "Cette adresse e-mail n'est pas valide.";
  }
  return null;
}

String? validatePassword(String? value) {
  if (value == null || value.isEmpty) return 'Saisissez votre mot de passe.';
  return null;
}

String? validateCurrentPassword(String? value) {
  if (value == null || value.isEmpty) {
    return 'Saisissez votre mot de passe actuel.';
  }
  return null;
}

/// Règle de la maquette : au moins 8 caractères dont un chiffre.
String? validateNewPassword(String? value) {
  final password = value ?? '';
  if (password.length < 8 || !password.contains(RegExp(r'\d'))) {
    return 'Au moins 8 caractères dont un chiffre.';
  }
  return null;
}

String? validatePasswordConfirmation(String? value, String newPassword) {
  if ((value ?? '') != newPassword) {
    return 'Les deux mots de passe ne correspondent pas.';
  }
  return null;
}

/// Numéro de téléphone : format libre avec indicatif possible
/// (ex. +229 01 44 01 49 48), 8 à 15 chiffres.
String? validatePhone(String? value) {
  final digits = (value ?? '').replaceAll(RegExp(r'[\s.\-]'), '');
  if (!RegExp(r'^\+?\d{8,15}$').hasMatch(digits)) {
    return 'Saisissez un numéro valide, par exemple +229 01 44 01 49 48.';
  }
  return null;
}
