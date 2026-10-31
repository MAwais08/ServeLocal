import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

/// Reusable service to fetch the user's exact current location (GPS / Geolocation).
class LocationService {
  static Future<String?> getCurrentLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return await _fallbackIpLocation();
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return await _fallbackIpLocation();
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return await _fallbackIpLocation();
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 6),
        ),
      );

      // Reverse geocode exact (lat, lon) to street/suburb/city using OpenStreetMap
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1&accept-language=en',
      );
      final res = await http.get(url, headers: {'User-Agent': 'ServLocalApp/1.0'}).timeout(const Duration(seconds: 4));

      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final address = json['address'] as Map<String, dynamic>?;
        if (address != null) {
          final road = address['road'] ?? address['street'] ?? address['pedestrian'] ?? address['neighbourhood'] ?? address['suburb'];
          final city = address['city'] ?? address['town'] ?? address['village'] ?? address['county'] ?? address['state_district'];
          final country = address['country'];

          List<String> parts = [];
          if (road != null && road.toString().isNotEmpty) parts.add(road.toString());
          if (city != null && city.toString().isNotEmpty) parts.add(city.toString());
          if (country != null && country.toString().isNotEmpty) parts.add(country.toString());

          if (parts.isNotEmpty) {
            return parts.join(', ');
          }
        }
        if (json['display_name'] != null) {
          return json['display_name'].toString();
        }
      }
    } catch (_) {}

    return await _fallbackIpLocation();
  }

  static Future<String> _fallbackIpLocation() async {
    try {
      final res = await http
          .get(Uri.parse('https://ipwho.is/'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final city = json['city'] as String?;
        final country = json['country'] as String?;
        if (city != null && city.isNotEmpty) {
          return country != null ? '$city, $country' : city;
        }
      }
    } catch (_) {}
    return '';
  }
}
