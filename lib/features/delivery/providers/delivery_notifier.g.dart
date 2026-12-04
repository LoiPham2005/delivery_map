// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'delivery_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(DeliveryNotifier)
final deliveryProvider = DeliveryNotifierProvider._();

final class DeliveryNotifierProvider
    extends $NotifierProvider<DeliveryNotifier, DeliveryState> {
  DeliveryNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'deliveryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$deliveryNotifierHash();

  @$internal
  @override
  DeliveryNotifier create() => DeliveryNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DeliveryState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DeliveryState>(value),
    );
  }
}

String _$deliveryNotifierHash() => r'b7f9d636f7480d8ecb790f15623c2991da687d0a';

abstract class _$DeliveryNotifier extends $Notifier<DeliveryState> {
  DeliveryState build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<DeliveryState, DeliveryState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DeliveryState, DeliveryState>,
              DeliveryState,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
