import 'package:location/location.dart';

class PhotoLocation {
  const PhotoLocation({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;
}

class LocationService {
  final Location _location = Location();

  Future<PhotoLocation?> tryGetPhotoLocation() async {
    final serviceEnabled =
        await _location.serviceEnabled() || await _location.requestService();
    if (!serviceEnabled) {
      return null;
    }

    var permissionStatus = await _location.hasPermission();
    if (permissionStatus != PermissionStatus.granted) {
      permissionStatus = await _location.requestPermission();
    }

    if (permissionStatus != PermissionStatus.granted) {
      return null;
    }

    final locationData = await _location.getLocation();
    if (locationData.latitude == null || locationData.longitude == null) {
      return null;
    }

    return PhotoLocation(
      latitude: locationData.latitude!,
      longitude: locationData.longitude!,
    );
  }
}
