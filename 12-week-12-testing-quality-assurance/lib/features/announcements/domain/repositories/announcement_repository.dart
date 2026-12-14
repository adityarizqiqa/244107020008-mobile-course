import '../../../../core/failures.dart';
import '../entities/announcement.dart';

/// Record result for Stale-While-Revalidate paginated announcement streams.
typedef AnnouncementPageResult = ({
  List<Announcement> announcements,
  bool hasMore,
  bool isFromCache,
  Failure? failure,
});

/// Pure Domain Repository Interface for Announcements
abstract interface class AnnouncementRepository {
  Future<({List<Announcement> announcements, bool hasMore, Failure? failure})>
  getAnnouncements({int page = 1, int limit = 10, bool forceRefresh = false});

  /// Streams local cached announcements immediately (if available), then
  /// revalidates from remote network and emits updated items.
  Stream<AnnouncementPageResult> watchAnnouncements({
    int page = 1,
    int limit = 10,
    bool forceRefresh = false,
  });

  Future<({Announcement? announcement, Failure? failure})> getAnnouncementById(
    int id,
  );
}
