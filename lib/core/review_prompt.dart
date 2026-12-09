import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Store rating, the way both stores require: only the system prompt, no question before it,
/// no reward, and the stores decide whether it really appears.
class ReviewPrompt {
  ReviewPrompt._();

  static const _lastAskedKey = 'review.last_asked_ms';
  static const gap = Duration(days: 120);

  /// After a good moment (the recipient confirmed «استلمت»): at most once per [gap].
  static Future<void> afterGoodMoment(SharedPreferences preferences) async {
    try {
      final last = preferences.getInt(_lastAskedKey);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (last != null && now - last < gap.inMilliseconds) return;
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      await preferences.setInt(_lastAskedKey, now);
      await review.requestReview();
    } catch (error) {
      debugPrint('[review] not shown: $error');
    }
  }

  /// The quiet «Rate Daira» line: opens the store page the server gives for this platform.
  static Future<void> openStorePage(String storeUrl) async {
    var uri = Uri.tryParse(storeUrl);
    if (uri == null) return;
    if (uri.host.contains('apple.com')) {
      uri = uri.replace(queryParameters: {...uri.queryParameters, 'action': 'write-review'});
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
