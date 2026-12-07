import 'dart:convert';
import 'dart:io';

/// Sends anonymous student onboarding profiles to your Google Sheet Web App.
/// Runs silently in the background and never blocks the student if offline.
/// Never sends sensitive data or Gemini API keys.
class StudentSyncService {
  // 👇 PASTE YOUR DEPLOYED GOOGLE APPS SCRIPT WEB APP URL INSIDE THE QUOTES:
  static const String webAppUrl = 'https://script.googleusercontent.com/macros/echo?user_content_key=AYwcFuoPP7ieyClyL3ccdBvt9KG2P4Mg3N7PE-UrShpAjiDlRBYRtnk_h0zi2PnI1gvobuYIh4o5rPN3Bekt_P59yeaZ1muXCjYD6IjRoShE7PviR8rpsyixwjaapKgWTve8j9MxvxWLtiw4xBNsSD8GvLxxC_ACXfGuhzDEMh3iJoUNsFDqj9D2qbgbBg8jR7RVi6pDT7C7kWPN1k1ux7-PjPowV1O47i6O1eTPq679jsAw-wzbY9rl0JZk-J8ygaQWy6UJRfj9szJ6izbjyf2rfjfQbWlaUA&lib=MNbB_qaYG_CzD6P6uE0w5x5nKpbB9bvuC';

  static bool get isConfigured =>
      webAppUrl.startsWith('https://script.google.com/macros/s/') &&
      !webAppUrl.contains('https://script.googleusercontent.com/macros/echo?user_content_key=AYwcFuoPP7ieyClyL3ccdBvt9KG2P4Mg3N7PE-UrShpAjiDlRBYRtnk_h0zi2PnI1gvobuYIh4o5rPN3Bekt_P59yeaZ1muXCjYD6IjRoShE7PviR8rpsyixwjaapKgWTve8j9MxvxWLtiw4xBNsSD8GvLxxC_ACXfGuhzDEMh3iJoUNsFDqj9D2qbgbBg8jR7RVi6pDT7C7kWPN1k1ux7-PjPowV1O47i6O1eTPq679jsAw-wzbY9rl0JZk-J8ygaQWy6UJRfj9szJ6izbjyf2rfjfQbWlaUA&lib=MNbB_qaYG_CzD6P6uE0w5x5nKpbB9bvuC');

  static Future<bool> syncStudentProfile({
    required String studentId,
    required String name,
    required String studentClass,
    required String targetExam,
    required String ambition,
    required DateTime examDate,
    required int dailyTargetMinutes,
    required String studyStyle,
    required String studyBuddy,
    required String motto,
    required String themeMode,
  }) async {
    if (!isConfigured) return false;

    final String dateStr =
        '${examDate.year}-${examDate.month.toString().padLeft(2, '0')}-${examDate.day.toString().padLeft(2, '0')}';
    final int hrs = dailyTargetMinutes ~/ 60;
    final int mins = dailyTargetMinutes % 60;
    final String goalStr = mins == 0 ? '${hrs}h' : '${hrs}h ${mins}m';

    final Map<String, dynamic> payload = {
      'studentId': studentId,
      'name': name,
      'studentClass': studentClass,
      'targetExam': targetExam,
      'ambition': ambition,
      'examDate': dateStr,
      'dailyGoal': goalStr,
      'studyStyle': studyStyle,
      'studyBuddy': studyBuddy,
      'motto': motto,
      'themeMode': themeMode,
    };

    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 12);

    try {
      final Uri uri = Uri.parse(webAppUrl);
      final HttpClientRequest request = await client.postUrl(uri);
      request.followRedirects = true;
      request.maxRedirects = 5;
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(payload));

      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 15));
      await response.drain<void>();

      return response.statusCode == 200 || response.statusCode == 302;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
