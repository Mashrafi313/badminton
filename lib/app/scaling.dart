import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// The Pixel 5 screen that the layouts were drawn for. `.w` and `.h` scale
/// with the screen's width and height, `.r` with the smaller of the two, and
/// `.sp` is for text.
const designSize = Size(851, 393);

/// Text follows the height, because phones in landscape are short. The width
/// holds it back on squarer screens such as tablets.
double scaleText(num size, ScreenUtil screen) =>
    size * math.min(screen.scaleHeight, screen.scaleWidth * 1.25);

/// Never smaller than a child's fingertip needs.
Size get tapSize => Size.square(math.max(44, 48.r));
