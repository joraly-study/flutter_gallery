import 'package:flutter/services.dart';

enum PermissionStatus {
  denied,
  granted,
}

class LocationData {
  const LocationData({
    this.latitude,
    this.longitude,
  });

  factory LocationData.fromMap(Map<Object?, Object?> map) {
    return LocationData(
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
    );
  }

  final double? latitude;
  final double? longitude;
}

class Location {
  static const MethodChannel _channel = MethodChannel(
    'flutter_gallery/location',
  );

  Future<bool> serviceEnabled() async {
    final enabled = await _channel.invokeMethod<bool>('serviceEnabled');
    return enabled ?? false;
  }

  Future<bool> requestService() async {
    final enabled = await _channel.invokeMethod<bool>('requestService');
    return enabled ?? false;
  }

  Future<PermissionStatus> hasPermission() async {
    final status = await _channel.invokeMethod<String>('hasPermission');
    return _mapPermission(status);
  }

  Future<PermissionStatus> requestPermission() async {
    final status = await _channel.invokeMethod<String>('requestPermission');
    return _mapPermission(status);
  }

  Future<LocationData> getLocation() async {
    final raw = await _channel.invokeMapMethod<Object?, Object?>('getLocation');
    return LocationData.fromMap(raw ?? const <Object?, Object?>{});
  }

  PermissionStatus _mapPermission(String? status) {
    return status == 'granted'
        ? PermissionStatus.granted
        : PermissionStatus.denied;
  }
}
