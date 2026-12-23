import 'package:chisa/core/deeplinks/deep_link.dart';
import 'package:chisa/core/share/share_service.dart';
import 'package:chisa/domain/entities/film.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('chisa://watch/:id 映射到 /watch/:id', () {
    expect(locationForDeepLink(Uri.parse('chisa://watch/A80')), '/watch/A80');
    expect(locationForDeepLink(Uri.parse('chisa:/watch/A80')), '/watch/A80');
    expect(
      locationForDeepLink(Uri.parse('chisa://watch/A%2F80')),
      '/watch/A%2F80',
    );
  });

  test('chisa://watch/:id/play?t= 映射到续播路由', () {
    expect(
      locationForDeepLink(Uri.parse('chisa://watch/A80/play?t=120')),
      '/watch/A80/play?t=120',
    );
    expect(
      locationForDeepLink(Uri.parse('chisa:/watch/A80/play')),
      '/watch/A80/play',
    );
    expect(
      locationForDeepLink(Uri.parse('chisa://watch/A80/play?t=oops')),
      '/watch/A80/play',
    );
    expect(
      locationForDeepLink(Uri.parse('chisa://watch/A80/play?t=-5')),
      '/watch/A80/play',
    );
    expect(
      locationForDeepLink(Uri.parse('chisa://watch/A80')),
      '/watch/A80',
    );
  });

  test('非本应用或缺少 id 的链接被忽略', () {
    expect(
      locationForDeepLink(Uri.parse('https://example.com/watch/A80')),
      isNull,
    );
    expect(locationForDeepLink(Uri.parse('chisa://watch')), isNull);
    expect(locationForDeepLink(Uri.parse('chisa://other/A80')), isNull);
  });

  test('分享链接与文案包含影片深链', () {
    const film = Film(
      id: 'A80',
      title: '测试影片',
      tags: [],
      durationMinutes: 10,
      artworkSeed: 1,
    );
    expect(shareLinkForFilm('A80'), 'chisa://watch/A80');
    expect(shareTextForFilm(film), contains('chisa://watch/A80'));
    expect(shareTextForFilm(film), contains('测试影片'));
  });
}
