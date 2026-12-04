// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'connectivity.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Máy có đang bật mạng (Wi-Fi / dữ liệu di động / dây) không.
///
/// Chỉ biết máy có NỐI mạng hay không — Wi-Fi có nhưng không vào được internet thì
/// vẫn báo `true`. Đủ cho việc nhắc người dùng bật mạng.

@ProviderFor(online)
final onlineProvider = OnlineProvider._();

/// Máy có đang bật mạng (Wi-Fi / dữ liệu di động / dây) không.
///
/// Chỉ biết máy có NỐI mạng hay không — Wi-Fi có nhưng không vào được internet thì
/// vẫn báo `true`. Đủ cho việc nhắc người dùng bật mạng.

final class OnlineProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, Stream<bool>>
    with $FutureModifier<bool>, $StreamProvider<bool> {
  /// Máy có đang bật mạng (Wi-Fi / dữ liệu di động / dây) không.
  ///
  /// Chỉ biết máy có NỐI mạng hay không — Wi-Fi có nhưng không vào được internet thì
  /// vẫn báo `true`. Đủ cho việc nhắc người dùng bật mạng.
  OnlineProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onlineProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onlineHash();

  @$internal
  @override
  $StreamProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<bool> create(Ref ref) {
    return online(ref);
  }
}

String _$onlineHash() => r'7fba3da348208195924831d27f5edbe938c8555c';
