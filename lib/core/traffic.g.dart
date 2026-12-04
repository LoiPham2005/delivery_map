// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'traffic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Bật / tắt lớp giao thông — nhớ lại sau khi tắt app.

@ProviderFor(TrafficNotifier)
final trafficProvider = TrafficNotifierProvider._();

/// Bật / tắt lớp giao thông — nhớ lại sau khi tắt app.
final class TrafficNotifierProvider
    extends $NotifierProvider<TrafficNotifier, bool> {
  /// Bật / tắt lớp giao thông — nhớ lại sau khi tắt app.
  TrafficNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'trafficProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$trafficNotifierHash();

  @$internal
  @override
  TrafficNotifier create() => TrafficNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(bool value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<bool>(value),
    );
  }
}

String _$trafficNotifierHash() => r'd3755c2f26b3502ba20eb99eb4e4c36cdb1eda01';

/// Bật / tắt lớp giao thông — nhớ lại sau khi tắt app.

abstract class _$TrafficNotifier extends $Notifier<bool> {
  bool build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<bool, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<bool, bool>,
              bool,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
