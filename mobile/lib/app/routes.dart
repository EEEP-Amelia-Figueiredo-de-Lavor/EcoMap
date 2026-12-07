/// Caminhos das rotas do app.
class Routes {
  const Routes._();

  static const splash = '/splash';
  static const login = '/login';
  static const register = '/register';
  static const verifyEmail = '/verify-email';
  static const forgotPassword = '/forgot-password';
  static const unlockAccount = '/unlock-account';
  static const twoFactor = '/two-factor';
  static const legal = '/legal'; // /legal/:document
  static const forcePassword = '/force-password';

  static const home = '/';
  static const chooseWaste = '/choose-waste';
  static const points = '/points'; // /points/:slug
  static const acceptedTypes = '/point-types'; // /point-types/:uuid

  static const learn = '/learn';
  static const profile = '/profile';
  static const editProfile = '/profile/edit';
  static const security = '/profile/security';
  static const changePassword = '/profile/security/password';
  static const devices = '/profile/security/devices';
  static const twoFactorSetup = '/profile/security/two-factor';
  static const privacy = '/profile/privacy';
  static const deleteAccount = '/profile/delete';

  static const suggest = '/suggest';
  static const suggestions = '/suggestions';

  static const admin = '/admin';

  static String legalDoc(String doc) => '$legal/$doc';
  static String pointsOf(String slug) => '$points/$slug';
  static String typesOf(String uuid) => '$acceptedTypes/$uuid';
  static String article(String slug) => '$learn/$slug';
  static String suggestion(String uuid) => '$suggestions/$uuid';

  /// Telas abertas sem login.
  static bool isPublic(String path) =>
      path == login ||
      path == register ||
      path == forgotPassword ||
      path == unlockAccount ||
      path == twoFactor ||
      path.startsWith('$legal/');

  static bool isAuthFlow(String path) =>
      path == login ||
      path == register ||
      path == forgotPassword ||
      path == twoFactor ||
      path == splash;
}
