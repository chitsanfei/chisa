import '../../domain/entities/film.dart';
import '../../domain/entities/home_feed.dart';
import '../../domain/repositories/home_repository.dart';

/// 数据层还没接站点前，用一份固定目录把界面跑通。
class MockHomeRepository implements HomeRepository {
  const MockHomeRepository();

  @override
  Future<HomeFeed> fetchHome() async {
    // 模拟一次很短的网络往返，让加载态可见。
    await Future<void>.delayed(const Duration(milliseconds: 220));
    return _feed;
  }
}

const _nightTrain = Film(
  id: 'night-train',
  title: '夜行列车',
  tagline: '雨夜的车厢里，她递来一把伞。',
  tags: ['原创', '奇幻', '悬疑'],
  durationMinutes: 24,
  artworkSeed: 1,
  progress: 0.42,
  progressLabel: 'EP.03',
);

const _deepSea = Film(
  id: 'deep-sea-echo',
  title: '深海回声',
  tagline: '在光到不了的地方，声音是唯一的坐标。',
  tags: ['恋爱', '治愈'],
  durationMinutes: 22,
  artworkSeed: 2,
  progress: 0.68,
  progressLabel: 'EP.02',
);

const _summerFireworks = Film(
  id: 'summer-fireworks',
  title: '夏末花火',
  tags: ['校园', '青春'],
  durationMinutes: 18,
  artworkSeed: 3,
  progress: 0.15,
  progressLabel: 'EP.01',
);

const _starPact = Film(
  id: 'star-pact',
  title: '星屑之约',
  tags: ['奇幻', '冒险'],
  durationMinutes: 26,
  artworkSeed: 4,
);

const _amberCity = Film(
  id: 'amber-city',
  title: '琥珀之城',
  tags: ['悬疑', '剧情'],
  durationMinutes: 24,
  artworkSeed: 5,
);

const _rainField = Film(
  id: 'rain-field',
  title: '雨色领域',
  tags: ['校园', '恋爱'],
  durationMinutes: 22,
  artworkSeed: 8,
);

const _lastTram = Film(
  id: 'last-tram',
  title: '末班电车',
  tags: ['都市', '悬疑'],
  durationMinutes: 23,
  artworkSeed: 10,
);

const _silenceFrequency = Film(
  id: 'silence-frequency',
  title: '静默频率',
  tags: ['科幻', '悬疑'],
  durationMinutes: 25,
  artworkSeed: 12,
);

const _glassHouse = Film(
  id: 'glass-house',
  title: '玻璃温室',
  tags: ['剧情', '文艺'],
  durationMinutes: 20,
  artworkSeed: 9,
);

const _moonMonologue = Film(
  id: 'moon-monologue',
  title: '月下独白',
  tags: ['治愈', '短篇'],
  durationMinutes: 12,
  artworkSeed: 6,
);

const _dayDream = Film(
  id: 'day-dream',
  title: '白昼梦',
  tags: ['原创', '实验'],
  durationMinutes: 15,
  artworkSeed: 7,
);

const _tideBetween = Film(
  id: 'tide-between',
  title: '潮汐之间',
  tags: ['恋爱', '奇幻'],
  durationMinutes: 21,
  artworkSeed: 11,
);

const _feed = HomeFeed(
  featured: _nightTrain,
  sections: [
    HomeSection(
      title: '继续观看',
      kind: HomeSectionKind.continueWatching,
      films: [_nightTrain, _deepSea, _summerFireworks],
    ),
    HomeSection(
      title: '本周热门',
      kind: HomeSectionKind.poster,
      films: [
        _starPact,
        _amberCity,
        _rainField,
        _lastTram,
        _silenceFrequency,
        _glassHouse,
      ],
    ),
    HomeSection(
      title: '新作上架',
      kind: HomeSectionKind.poster,
      films: [
        _moonMonologue,
        _dayDream,
        _tideBetween,
        _summerFireworks,
        _deepSea,
      ],
    ),
    HomeSection(
      title: '短篇精选',
      kind: HomeSectionKind.poster,
      films: [_moonMonologue, _glassHouse, _dayDream, _rainField],
    ),
  ],
);
