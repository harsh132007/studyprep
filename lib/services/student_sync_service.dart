import 'dart:convert';
import 'dart:io';

class StudentSyncResult {
  final bool ok;
  final String message;

  const StudentSyncResult({required this.ok, required this.message});
}

/// Sends student onboarding profiles to your Google Sheet Web App.
/// Properly handles Content-Length + Google Apps Script's 302 redirect.
class StudentSyncService {
  // 👇 PASTE YOUR DEPLOYED GOOGLE APPS SCRIPT /exec WEB APP URL HERE:
  static const String webAppUrl = 'https://script.google.com/macros/s/AKfycbxbx2AK6hwfh3aD0D8FMIgV-oaqB2VuPQPsQ3Gfnh8IgHrWMAaRf2E_SawdjkqWIUNv/exec';

  static bool get isConfigured =>
      webAppUrl.trim().startsWith('https://script.google.com/macros/s/') &&
      !webAppUrl.contains('https://script.google.com/macros/s/AKfycbxbx2AK6hwfh3aD0D8FMIgV-oaqB2VuPQPsQ3Gfnh8IgHrWMAaRf2E_SawdjkqWIUNv/exec');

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
    final res = await syncStudentProfileDetailed(
      studentId: studentId,
      name: name,
      studentClass: studentClass,
      targetExam: targetExam,
      ambition: ambition,
      examDate: examDate,
      dailyTargetMinutes: dailyTargetMinutes,
      studyStyle: studyStyle,
      studyBuddy: studyBuddy,
      motto: motto,
      themeMode: themeMode,
    );
    return res.ok;
  }

  static Future<StudentSyncResult> syncStudentProfileDetailed({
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
    final String url = webAppUrl.trim();
    if (!isConfigured) {
      return const StudentSyncResult(
        ok: false,
        message:
            'Web App URL is not set in student_sync_service.dart yet.',
      );
    }
    if (url.endsWith('/dev')) {
      return const StudentSyncResult(
        ok: false,
        message:
            'You pasted a /dev test URL. Copy the /exec URL from Deploy → New deployment.',
      );
    }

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

    final List<int> bodyBytes = utf8.encode(jsonEncode(payload));
    final HttpClient client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);

    try {
      final Uri uri = Uri.parse(url);
      final HttpClientRequest request = await client.postUrl(uri);
      // Disable auto-redirect on POST so we can follow Google's 302 cleanly via GET
      request.followRedirects = false;
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'text/plain; charset=utf-8',
      );
      request.contentLength = bodyBytes.length;
      request.add(bodyBytes);

      final HttpClientResponse response =
          await request.close().timeout(const Duration(seconds: 20));

      // Handle Google Apps Script's standard 302 redirect after executing doPost()
      if (response.statusCode == 301 ||
          response.statusCode == 302 ||
          response.statusCode == 303 ||
          response.statusCode == 307) {
        final String location = response.headers.value('location') ?? '';
        await response.drain<void>();

        if (location.contains('accounts.google.com')) {
          return const StudentSyncResult(
            ok: false,
            message:
                'Access blocked by Google! Open Apps Script → Deploy → Manage deployments → set "Who has access" to Anyone.',
          );
        }

        if (location.isNotEmpty) {
          final HttpClientRequest getReq =
              await client.getUrl(Uri.parse(location));
          getReq.followRedirects = true;
          final HttpClientResponse getRes =
              await getReq.close().timeout(const Duration(seconds: 15));
          final String replyBody =
              await getRes.transform(utf8.decoder).join();
          return _parseAppsScriptReply(getRes.statusCode, replyBody);
        }
      }

      final String body = await response.transform(utf8.decoder).join();
      return _parseAppsScriptReply(response.statusCode, body);
    } on SocketException {
      return const StudentSyncResult(
        ok: false,
        message: 'No internet connection on this device.',
      );
    } catch (e) {
      return StudentSyncResult(
        ok: false,
        message: 'Sync error: ${e.toString()}',
      );
    } finally {
      client.close(force: true);
    }
  }

  static StudentSyncResult _parseAppsScriptReply(int statusCode, String body) {
    final String trimmed = body.trim();
    if (trimmed.contains('"status":"ok"') ||
        trimmed.contains('"status": "ok"')) {
      return const StudentSyncResult(
        ok: true,
        message: 'Synced to your Google Sheet!',
      );
    }
    try {
      final dynamic decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        if (decoded['status'] == 'ok') {
          return const StudentSyncResult(
            ok: true,
            message: 'Synced to your Google Sheet!',
          );
        }
        if (decoded['message'] != null) {
          return StudentSyncResult(
            ok: false,
            message: 'Script error: ${decoded['message']}',
          );
        }
      }
    } catch (_) {}

    if (trimmed.toLowerCase().contains('<!doctype html>') ||
        trimmed.toLowerCase().contains('<html')) {
      return const StudentSyncResult(
        ok: false,
        message:
            'Google returned an HTML page instead of JSON. Re-deploy Apps Script with Execute as: Me and Who has access: Anyone.',
      );
    }

    return StudentSyncResult(
      ok: false,
      message: 'Unexpected reply (HTTP $statusCode). Check Apps Script deployment.',
    );
  }
}
