import 'film.dart';

enum HomeSectionKind { continueWatching, poster }

class HomeSection {
  const HomeSection({
    required this.title,
    required this.kind,
    required this.films,
  });

  final String title;
  final HomeSectionKind kind;
  final List<Film> films;
}

class HomeFeed {
  const HomeFeed({required this.featured, required this.sections});

  final Film featured;
  final List<HomeSection> sections;
}
