import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Mobile-first phone frame for Flutter web.
///
/// - `< 768px` / native: full-bleed, unchanged.
/// - `>= 768px` web: centered 430px shell so scaffolds, nav, sheets and
///   snackbars stay inside the phone proportions (wraps [MaterialApp]).
class WebPhoneFrame extends StatelessWidget {
  const WebPhoneFrame({super.key, required this.child});

  static const double breakpoint = 768;
  static const double phoneWidth = 430;
  static const double phoneMaxHeight = 900;
  static const double phoneHeightFactor = 0.92;
  static const double phoneRadius = 32;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return child;

    return LayoutBuilder(
      builder: (context, constraints) {
        final mq = MediaQuery.maybeOf(context);
        final screenW = mq?.size.width ?? constraints.maxWidth;
        final screenH = mq?.size.height ?? constraints.maxHeight;

        if (!screenW.isFinite || screenW < breakpoint) {
          return child;
        }

        final frameH = math.min(phoneMaxHeight, screenH * phoneHeightFactor);
        final base = mq ?? MediaQueryData.fromView(View.of(context));

        return ColoredBox(
          color: const Color(0xFF060E0A),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topCenter,
                radius: 1.15,
                colors: [Color(0xFF132A1F), Color(0xFF060E0A)],
              ),
            ),
            child: Center(
              child: Container(
                width: phoneWidth,
                height: frameH,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(phoneRadius),
                  border: Border.all(
                    color: const Color.fromRGBO(163, 230, 53, 0.15),
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0xBF000000),
                      blurRadius: 60,
                      offset: Offset(0, 25),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: MediaQuery(
                  data: base.copyWith(
                    size: Size(phoneWidth, frameH),
                    // Keep padding/viewInsets usable inside the frame.
                    padding: base.padding,
                    viewPadding: base.viewPadding,
                    viewInsets: base.viewInsets,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
