/// Removes card secrets from a message before it leaves the phone.
///
/// The server does the same again, but the rule for this app is that a full
/// card number, CVV or expiry never reaches any API.
class MessageSanitizer {
  const MessageSanitizer._();

  static final RegExp _cardNumber = RegExp(
    r'(?<!\d)(?:\d{13,19}|\d{4}[ -]\d{4}[ -]\d{4}[ -]\d{1,7}|\d{4}[ -]\d{6}[ -]\d{5})(?!\d)',
  );
  static final RegExp _cvv = RegExp(r'\b(?:cvv2?|cvc)\b[^\d\n]{0,12}\d{3,4}\b', caseSensitive: false);
  static final RegExp _expiry = RegExp(
    r'\b(?:exp(?:iry|ires)?|valid (?:thru|till|upto))\b[^\d\n]{0,12}\d{1,2}\s*[/-]\s*\d{2,4}\b',
    caseSensitive: false,
  );
  static final RegExp _otp = RegExp(
    r'\b(?:otp|m?pin|passcode)\b[^\d\n]{0,12}\d{4,8}\b',
    caseSensitive: false,
  );

  static String clean(String text) => text
      .replaceAllMapped(_cardNumber, (m) {
        final digits = m[0]!.replaceAll(RegExp(r'\D'), '');
        return 'ending ${digits.substring(digits.length - 4)}';
      })
      .replaceAll(_cvv, '')
      .replaceAll(_expiry, '')
      .replaceAll(_otp, '')
      .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
      .trim();

  static bool hasSecrets(String text) =>
      [_cardNumber, _cvv, _expiry, _otp].any((pattern) => pattern.hasMatch(text));
}
