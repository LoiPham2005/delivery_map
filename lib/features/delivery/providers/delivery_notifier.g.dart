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

String _$deliveryNotifierHash() => r'2e009c1ee5b288a465c5897858f801a048658d65';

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
