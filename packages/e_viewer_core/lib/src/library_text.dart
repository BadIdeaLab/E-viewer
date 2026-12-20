import 'package:flutter/widgets.dart';

String libraryText(BuildContext context, String en, String zh) =>
    Localizations.localeOf(context).languageCode == 'zh' ? zh : en;
