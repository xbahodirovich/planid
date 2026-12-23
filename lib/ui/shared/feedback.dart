import 'package:flutter/material.dart';

/// Shows a quiet snackbar. Used by placeholder actions until the data layer
/// lands in step 2.
void showComingSoonSnack(BuildContext context, String feature) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('$feature arrives with the next build step.')),
    );
}
