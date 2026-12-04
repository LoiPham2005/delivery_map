// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'delivery_store.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(deliveryStore)
final deliveryStoreProvider = DeliveryStoreProvider._();

final class DeliveryStoreProvider
    extends $FunctionalProvider<DeliveryStore, DeliveryStore, DeliveryStore>
    with $Provider<DeliveryStore> {
  DeliveryStoreProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deliveryStoreProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deliveryStoreHash();

  @$internal
  @override
  $ProviderElement<DeliveryStore> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DeliveryStore create(Ref ref) {
    return deliveryStore(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeliveryStore value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeliveryStore>(value),
    );
  }
}

String _$deliveryStoreHash() => r'b91d116beff4eea4828736238458f30a4a2a9b6c';
