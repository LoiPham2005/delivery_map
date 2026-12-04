// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'place_service.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(placeService)
final placeServiceProvider = PlaceServiceProvider._();

final class PlaceServiceProvider
    extends $FunctionalProvider<PlaceService, PlaceService, PlaceService>
    with $Provider<PlaceService> {
  PlaceServiceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'placeServiceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$placeServiceHash();

  @$internal
  @override
  $ProviderElement<PlaceService> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlaceService create(Ref ref) {
    return placeService(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlaceService value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlaceService>(value),
    );
  }
}

String _$placeServiceHash() => r'0c9f7bc9ee0c4ba4d791811e4d4c54c66dfc9a58';
