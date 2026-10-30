// Contracts only. The phase-1 app never constructs an HTTP transport.
// A future PHP implementation can inject an authenticated transport here.
class ApiRequest {
  const ApiRequest(this.path, {this.body = const {}, this.query = const {}});
  final String path;
  final Map<String, Object?> body;
  final Map<String, String> query;
}

class ApiResponse {
  const ApiResponse(this.status, this.body);
  final int status;
  final Map<String, Object?> body;
}

abstract class ApiTransport {
  Future<ApiResponse> get(ApiRequest request);
  Future<ApiResponse> post(ApiRequest request);
}

abstract final class FutureApiPaths {
  static const googleAuth = '/api/auth/google';
  static const syncEvents = '/api/sync/events';
  static const backupUpload = '/api/backup/upload';
  static const backupLatest = '/api/backup/latest';
  static const backupRestore = '/api/backup/restore';
  static const config = '/api/config';
  static const announcements = '/api/announcements/active';
  static const events = '/api/events';
  static const adVerify = '/api/ads/verify';
  static const purchaseVerify = '/api/purchases/verify';
  static const leaderboards = '/api/leaderboards';
  static const leaderboardSubmit = '/api/leaderboards/submit';
}
