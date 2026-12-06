import 'dart:async';

import 'package:web/web.dart';

/// Fades out and removes the `#splash` element of `web/index.html`.
void hideSplash() {
  final splash = document.getElementById('splash');
  if (splash == null) return;
  splash.classList.add('hidden');
  Timer(const Duration(milliseconds: 350), () => splash.remove());
}
