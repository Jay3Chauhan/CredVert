/// Centralized Asset paths for Credvert.
class AppAssets {
  const AppAssets._();

  // Local, self-contained Lottie illustrations.
  static const cardFan = 'assets/lottie/card_fan.json';
  static const vaultLocked = 'assets/lottie/vault_locked.json';
  static const walletEmpty = 'assets/lottie/wallet_empty.json';
  static const shortlistEmpty = 'assets/lottie/shortlist_empty.json';
  static const compareCards = 'assets/lottie/compare_cards.json';
  static const noResults = 'assets/lottie/no_results.json';
  static const spendingEmpty = 'assets/lottie/spending_empty.json';

  static const assistantWelcome = 'assets/lottie/assistant_welcome.json';
  static const assistantHistory = 'assets/lottie/assistant_history.json';
  static const assistantSearching = 'assets/lottie/assistant_searching.json';
  static const assistantWriting = 'assets/lottie/assistant_writing.json';
  static const assistantConfirmed = 'assets/lottie/assistant_confirmed.json';

  static const loadingCards = 'assets/lottie/loading_cards.json';
  static const loadingDots = 'assets/lottie/loading_dots.json';
  static const loadError = 'assets/lottie/load_error.json';
  static const offline = 'assets/lottie/offline.json';
  static const offlineMark = 'assets/lottie/offline_mark.json';
  static const alert = 'assets/lottie/alert.json';
  static const success = 'assets/lottie/success.json';
  static const maintenance = 'assets/lottie/maintenance.json';
  static const update = 'assets/lottie/update.json';
  static const featurePaused = 'assets/lottie/feature_paused.json';

  // Network Logos (PNG - High Resolution 512x512 with transparent background)
  static const String logoVisa = 'assets/network-logo/visa.png';
  static const String logoMastercard = 'assets/network-logo/mastercard.png';
  static const String logoAmex = 'assets/network-logo/amex.png';
  static const String logoRupay = 'assets/network-logo/rupay.png';
  static const String logoDinersClub = 'assets/network-logo/dinersclub.png';
  static const String logoDiscover = 'assets/network-logo/discover.png';

  // Network Logos (SVG counterparts)
  static const String svgVisa = 'assets/network-logo/visa.svg';
  static const String svgMastercard = 'assets/network-logo/mastercard.svg';
  static const String svgAmex = 'assets/network-logo/amex.svg';
  static const String svgRupay = 'assets/network-logo/RuPay.svg';
  static const String svgDinersClub = 'assets/network-logo/dinersclub.svg';
  static const String svgDiscover = 'assets/network-logo/discover.svg';

  /// Resolves a network string (e.g. 'Visa Infinite', 'Mastercard World', 'RuPay / Visa', 'Amex')
  /// to its high-resolution PNG asset path, or null if unknown.
  static String? getNetworkLogoPng(String network) {
    final lower = network.toLowerCase().trim();
    if (lower.contains('visa')) {
      return logoVisa;
    } else if (lower.contains('mastercard') || lower.contains('master card')) {
      return logoMastercard;
    } else if (lower.contains('amex') || lower.contains('american express')) {
      return logoAmex;
    } else if (lower.contains('rupay')) {
      return logoRupay;
    } else if (lower.contains('diners') || lower.contains('diners club')) {
      return logoDinersClub;
    } else if (lower.contains('discover')) {
      return logoDiscover;
    }
    return null;
  }

  /// Resolves a network string to its SVG asset path, or null if unknown.
  static String? getNetworkLogoSvg(String network) {
    final lower = network.toLowerCase().trim();
    if (lower.contains('visa')) {
      return svgVisa;
    } else if (lower.contains('mastercard') || lower.contains('master card')) {
      return svgMastercard;
    } else if (lower.contains('amex') || lower.contains('american express')) {
      return svgAmex;
    } else if (lower.contains('rupay')) {
      return svgRupay;
    } else if (lower.contains('diners') || lower.contains('diners club')) {
      return svgDinersClub;
    } else if (lower.contains('discover')) {
      return svgDiscover;
    }
    return null;
  }
}
