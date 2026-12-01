import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as gsi;

/// Web-only GIS button — `authenticate()` is unsupported on web.
Widget buildGoogleSignInButton() {
  return gsi.renderButton(
    configuration: gsi.GSIButtonConfiguration(
      theme: gsi.GSIButtonTheme.outline,
      size: gsi.GSIButtonSize.large,
      text: gsi.GSIButtonText.continueWith,
      shape: gsi.GSIButtonShape.pill,
      logoAlignment: gsi.GSIButtonLogoAlignment.left,
      minimumWidth: 320,
    ),
  );
}
