import '../entities/search.dart';

abstract interface class SearchRepository {
  Future<SearchResult> search(SearchQuery query);
}
