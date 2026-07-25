import '../models/models.dart';
import 'api_client.dart';

class JobService {
  final ApiClient _api;

  JobService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<JobPost> post(JobDraft draft, String id) async {
    final res = await _api.post('/job-posts', {
      'category': draft.category,
      'title': draft.title,
      'description': draft.description,
      'location': draft.location,
      'urgency': draft.urgency,
      'budget': draft.budget,
    });

    if (res is Map<String, dynamic> && res.containsKey('jobPost')) {
      return JobPost.fromJson(res['jobPost'] as Map<String, dynamic>);
    }
    throw ApiException(statusCode: 500, message: 'Failed to post job');
  }

  Future<List<JobPost>> fetchJobs() async {
    final res = await _api.get('/job-posts');
    if (res is List) {
      return res.map((e) => JobPost.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }
}
