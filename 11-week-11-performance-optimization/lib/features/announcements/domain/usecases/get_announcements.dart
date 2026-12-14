import '../../../../core/failures.dart';
import '../entities/announcement.dart';
import '../repositories/announcement_repository.dart';

/// Pure Domain Use Case: Fetch campus announcements with pagination & SWR.
class GetAnnouncements {
  const GetAnnouncements(this._repository);

  final AnnouncementRepository _repository;

  Future<({List<Announcement> announcements, bool hasMore, Failure? failure})>
  call({int page = 1, int limit = 10, bool forceRefresh = false}) {
    return _repository.getAnnouncements(
      page: page,
      limit: limit,
      forceRefresh: forceRefresh,
    );
  }

  Stream<AnnouncementPageResult> watch({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  }) {
    return _repository.watchAnnouncements(
      page: page,
      limit: limit,
      forceRefresh: forceRefresh,
    );
  }
}
