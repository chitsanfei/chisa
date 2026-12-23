import 'package:chisa/data/providers/content_providers.dart';
import 'package:chisa/data/providers/hanime_providers.dart';
import 'package:chisa/data/remote/hanime_exception.dart';
import 'package:chisa/domain/entities/film_detail.dart';
import 'package:chisa/domain/repositories/detail_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('详情 provider 失败后不再自动重试，交给界面手动重试', () async {
    final repository = _FailingDetailRepository();
    final container = ProviderContainer(
      overrides: [detailRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(filmDetailProvider('1').future),
      throwsA(isA<HanimeException>()),
    );

    expect(repository.calls, 1);
    expect(container.read(filmDetailProvider('1')).hasError, isTrue);
  });
}

class _FailingDetailRepository implements DetailRepository {
  int calls = 0;

  @override
  Future<FilmDetail> fetchDetail(String videoId, {bool refresh = false}) async {
    calls++;
    throw const HanimeException(HanimeErrorCode.unknown);
  }
}
