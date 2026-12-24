import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const androidTestBannerId = 'ca-app-pub-3940256099942544/9214589741';

bool get adsQaEnabled => kDebugMode && !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android &&
    const bool.fromEnvironment('ANIME_KITCHEN_ADS_QA');

final adsQaEnabledProvider = Provider<bool>((ref) => adsQaEnabled);
