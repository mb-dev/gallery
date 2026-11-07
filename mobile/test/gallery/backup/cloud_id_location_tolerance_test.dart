import 'package:flutter_test/flutter_test.dart';
import 'package:immich_mobile/infrastructure/repositories/local_asset.repository.dart';
import 'package:immich_mobile/utils/option.dart';

import '../../medium/repository_context.dart';

void main() {
  late MediumRepositoryContext ctx;
  late LocalAssetRepository sut;
  late String userId;

  setUp(() async {
    ctx = MediumRepositoryContext();
    sut = LocalAssetRepository(ctx.db);
    userId = (await ctx.newUser()).id;
  });

  tearDown(() async {
    await ctx.dispose();
  });

  Future<(String?, String?)> reconcile({required double? localLatitude, required double? localLongitude}) async {
    final remoteAsset = await ctx.newRemoteAsset(ownerId: userId);
    final cloudIdAsset = await ctx.newRemoteAssetCloudId(
      id: remoteAsset.id,
      latitude: .fromNullable(37.594158),
      longitude: .fromNullable(-122.296944),
    );
    final localAsset = await ctx.newLocalAsset(
      checksumOption: const Option.none(),
      iCloudId: cloudIdAsset.cloudId,
      createdAt: cloudIdAsset.createdAt,
      adjustmentTime: cloudIdAsset.adjustmentTime,
      latitude: localLatitude,
      longitude: localLongitude,
    );

    await sut.reconcileHashesFromCloudId();
    return ((await sut.getById(localAsset.id))?.checksum, remoteAsset.checksum);
  }

  test('matches when location differs only by rounding to 6 decimals', () async {
    final (checksum, remoteChecksum) = await reconcile(localLatitude: 37.59415833333333, localLongitude: -122.296945);

    expect(checksum, remoteChecksum);
  });

  test('does not match a location more than about a metre away', () async {
    final (checksum, _) = await reconcile(localLatitude: 37.59418, localLongitude: -122.296944);

    expect(checksum, isNull);
  });

  test('does not match when only one side has a location', () async {
    final (checksum, _) = await reconcile(localLatitude: null, localLongitude: null);

    expect(checksum, isNull);
  });
}
