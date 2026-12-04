// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_places_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Địa điểm người dùng tự lưu (kèm biểu tượng) — giữ lại sau khi tắt app.

@ProviderFor(SavedPlacesNotifier)
final savedPlacesProvider = SavedPlacesNotifierProvider._();

/// Địa điểm người dùng tự lưu (kèm biểu tượng) — giữ lại sau khi tắt app.
final class SavedPlacesNotifierProvider
    extends $NotifierProvider<SavedPlacesNotifier, List<Place>> {
  /// Địa điểm người dùng tự lưu (kèm biểu tượng) — giữ lại sau khi tắt app.
  SavedPlacesNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'savedPlacesProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$savedPlacesNotifierHash();

  @$internal
  @override
  SavedPlacesNotifier create() => SavedPlacesNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Place> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Place>>(value),
    );
  }
}

String _$savedPlacesNotifierHash() =>
    r'07c8897938d3a9aaf82eeca5917e647c96bb9047';

/// Địa điểm người dùng tự lưu (kèm biểu tượng) — giữ lại sau khi tắt app.

abstract class _$SavedPlacesNotifier extends $Notifier<List<Place>> {
  List<Place> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final ref = this.ref as $Ref<List<Place>, List<Place>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<Place>, List<Place>>,
              List<Place>,
              Object?,
              Object?
            >;
    element.handleCreate(ref, build);
  }
}
