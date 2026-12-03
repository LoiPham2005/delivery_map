// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'location.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Vị trí thật của máy — xin quyền như Google Maps, rồi theo dõi liên tục.

@ProviderFor(MyLocationNotifier)
final myLocationProvider = MyLocationNotifierProvider._();

/// Vị trí thật của máy — xin quyền như Google Maps, rồi theo dõi liên tục.
final class MyLocationNotifierProvider
    extends $NotifierProvider<MyLocationNotifier, MyLocation> {
  /// Vị trí thật của máy — xin quyền như Google Maps, rồi theo dõi liên tục.
  MyLocationNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'myLocationProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$myLocationNotifierHash();

  @$internal
  @override
  MyLocationNotifier create() => MyLocationNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MyLocation value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MyLocation>(value),
    );
  }
}

String _$myLocationNotifierHash() =>
    r'22626ce873bbb93994d1a3c9952eefdce9d87ed7';

/// Vị trí thật của máy — xin quyền như Google Maps, rồi theo dõi liên tục.

abstract class _$MyLocationNotifier extends $Notifier<MyLocation> {
  MyLocation build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<MyLocation, MyLocation>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MyLocation, MyLocation>,
              MyLocation,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
