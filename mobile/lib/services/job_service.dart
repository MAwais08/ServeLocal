import '../data/mock_data.dart';
import '../models/models.dart';
import 'api_client.dart';

class JobService {
  final ApiClient _api;

  JobService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<JobPost> createJobPost({
    required String categoryId,
    required String title,
    required String description,
    required String address,
    required String areaLabel,
    required String urgency,
    required String budgetMode,
    double? budgetMin,
    double? budgetMax,
    List<String>? photoUrls,
  }) async {
    final payload = <String, dynamic>{
      'categoryId': categoryId,
      'title': title,
      'description': description,
      'address': address,
      'areaLabel': areaLabel,
      'urgency': urgency,
      'budgetMode': budgetMode,
    };
    if (budgetMode == 'SET_RANGE') {
      if (budgetMin != null) payload['budgetMin'] = budgetMin;
      if (budgetMax != null) payload['budgetMax'] = budgetMax;
    }
    if (photoUrls != null && photoUrls.isNotEmpty) {
      payload['photoUrls'] = photoUrls;
    }

    final res = await _api.post('/job-posts', payload);
    if (res is Map<String, dynamic>) {
      return JobPost.fromJson(res);
    }
    throw ApiException(statusCode: 500, message: 'Failed to create job post');
  }

  Future<List<JobPost>> fetchMyJobPosts() async {
    final res = await _api.get('/job-posts/my-jobs');
    if (res is Map<String, dynamic> && res['jobPosts'] is List) {
      return (res['jobPosts'] as List)
          .map((e) => JobPost.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  Future<List<JobPost>> fetchJobBoard() async {
    final res = await _api.get('/job-posts');
    if (res is Map<String, dynamic> && res['jobPosts'] is List) {
      return (res['jobPosts'] as List)
          .map((e) => JobPost.fromJson(e as Map<String, dynamic>))
          .toList();
    } else if (res is List) {
      return res.map((e) => JobPost.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  Future<JobPost> fetchJobPostDetail(String id) async {
    final res = await _api.get('/job-posts/$id');
    if (res is Map<String, dynamic>) {
      return JobPost.fromJson(res);
    }
    throw ApiException(statusCode: 404, message: 'Job post not found');
  }

  Future<JobOffer> sendOffer(
    String jobPostId, {
    required double price,
    required int estimatedMinutes,
    required String message,
  }) async {
    final res = await _api.post('/job-posts/$jobPostId/offers', {
      'price': price,
      'estimatedMinutes': estimatedMinutes,
      'message': message,
    });
    if (res is Map<String, dynamic>) {
      return JobOffer.fromJson(res);
    }
    throw ApiException(statusCode: 500, message: 'Failed to send offer');
  }

  Future<Map<String, dynamic>> acceptOffer(String offerId) async {
    final res = await _api.post('/offers/$offerId/accept', {});
    if (res is Map<String, dynamic>) {
      return res;
    }
    throw ApiException(statusCode: 500, message: 'Failed to accept offer');
  }

  Future<Map<String, dynamic>> declineOffer(String offerId) async {
    final res = await _api.post('/offers/$offerId/decline', {});
    if (res is Map<String, dynamic>) {
      return res;
    }
    throw ApiException(statusCode: 500, message: 'Failed to decline offer');
  }

  Future<JobPost> cancelJobPost(String id) async {
    final res = await _api.post('/job-posts/$id/cancel', {});
    if (res is Map<String, dynamic>) {
      return JobPost.fromJson(res);
    }
    throw ApiException(statusCode: 500, message: 'Failed to cancel job post');
  }

  // Deprecated stub kept for backwards compatibility
  Future<JobPost> post(JobDraft draft, String id) async {
    return createJobPost(
      categoryId: '00000000-0000-0000-0000-000000000000',
      title: draft.title,
      description: draft.description,
      address: draft.location,
      areaLabel: 'Local Area',
      urgency: 'ASAP',
      budgetMode: 'OPEN_TO_QUOTES',
    );
  }

  // Deprecated stub kept for backwards compatibility
  Future<List<JobPost>> fetchJobs() async {
    return fetchJobBoard();
  }
}
