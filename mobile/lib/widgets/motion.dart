import 'package:flutter/material.dart';

/// Returns [base] normally, or [Duration.zero] when the user has requested
/// reduced motion (an OS-level accessibility setting Flutter surfaces via
/// MediaQuery). Every new `.animate(...)` call added by the visual-refresh
/// work should route its duration through this, so reduced-motion users get
/// an instant result instead of a forced animation.
Duration slMotion(BuildContext context, Duration base) =>
    MediaQuery.of(context).disableAnimations ? Duration.zero : base;
