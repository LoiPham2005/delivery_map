// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'map_style.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(MapStyleNotifier)
final mapStyleProvider = MapStyleNotifierProvider._();

final class MapStyleNotifierProvider
    extends $NotifierProvider<MapStyleNotifier, MapStyle> {
  MapStyleNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mapStyleProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mapStyleNotifierHash();

  @$internal
  @override
  MapStyleNotifier create() => MapStyleNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MapStyle value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MapStyle>(value),
    );
  }
}

String _$mapStyleNotifierHash() => r'e51039335b6bac26d87aef9289a269c2350d1bda';

abstract class _$MapStyleNotifier extends $Notifier<MapStyle> {
  MapStyle build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<MapStyle, MapStyle>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MapStyle, MapStyle>,
              MapStyle,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
