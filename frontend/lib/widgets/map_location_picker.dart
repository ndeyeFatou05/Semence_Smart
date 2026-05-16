import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;   // ← AJOUTEZ
import 'dart:convert';                      // ← AJOUTEZ

class MapLocationPicker extends StatefulWidget {
  final Function(LatLng position, String adresse, String zone) onLocationSelected;

  const MapLocationPicker({Key? key, required this.onLocationSelected})
      : super(key: key);

  @override
  State<MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker> {
  final MapController _mapController = MapController();
  LatLng _selectedPosition = LatLng(14.4974, -14.4524);
  String _adresse = "Appuyez sur la carte pour choisir";
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _detecterPosition();
  }

  Future<void> _detecterPosition() async {
    setState(() => _loading = true);
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _adresse = "Permission GPS refusée";
          _loading = false;
        });
        return;
      }

      Position pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      LatLng nouvellePosition = LatLng(pos.latitude, pos.longitude);
      String adresse = await _getAdresse(pos.latitude, pos.longitude);
      String zone = _determinerZone(pos.latitude, pos.longitude);

      setState(() {
        _selectedPosition = nouvellePosition;
        _adresse = adresse;
        _loading = false;
      });

      _mapController.move(nouvellePosition, 12);
      widget.onLocationSelected(nouvellePosition, adresse, zone);
    } catch (e) {
      setState(() {
        _adresse = "Impossible de détecter la position";
        _loading = false;
      });
    }
  }
Future<String> _getAdresse(double lat, double lng) async {
    // D'abord essayer geocoding normal
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        Placemark p = placemarks[0];
        List<String> parts = [];
        if (p.subLocality != null && p.subLocality!.isNotEmpty)
          parts.add(p.subLocality!);
        if (p.locality != null && p.locality!.isNotEmpty)
          parts.add(p.locality!);
        if (p.administrativeArea != null && p.administrativeArea!.isNotEmpty)
          parts.add(p.administrativeArea!);
        if (parts.isNotEmpty) return parts.join(', ');
      }
    } catch (_) {}

    // Si geocoding échoue → utiliser Nominatim OpenStreetMap
    try {
      final response = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json&accept-language=fr'
        ),
        headers: {'User-Agent': 'SemenceSmart/1.0'},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final address = data['address'];

        String nom = '';
        if (address['village'] != null) nom = address['village'];
        else if (address['town'] != null) nom = address['town'];
        else if (address['city'] != null) nom = address['city'];
        else if (address['municipality'] != null) nom = address['municipality'];
        else if (address['county'] != null) nom = address['county'];

        String region = address['state'] ?? '';

        if (nom.isNotEmpty && region.isNotEmpty) return '$nom, $region';
        if (nom.isNotEmpty) return nom;
        if (region.isNotEmpty) return region;
      }
    } catch (_) {}

    // Fallback : coordonnées
    return "${lat.toStringAsFixed(4)}° N, ${lng.abs().toStringAsFixed(4)}° O";
  }

  String _determinerZone(double lat, double lng) {
    if (lat >= 15.5) return "Nord";
    if (lat >= 14.8 && lng <= -15.0) return "Vallée du Fleuve";
    if (lat >= 14.4 && lat < 14.9 && lng >= -17.6 && lng <= -16.5)
      return "Littoral - Niayes";
    if (lat >= 13.8 && lat < 14.8) return "Centre";
    if (lat >= 13.0 && lat < 13.8) return "Sud";
    if (lat < 13.0) return "Casamance";
    return "Centre";
  }

  Future<void> _onMapTap(TapPosition tapPosition, LatLng point) async {
    if (point.latitude < 12.0 ||
        point.latitude > 16.7 ||
        point.longitude < -17.7 ||
        point.longitude > -11.3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Veuillez sélectionner une position au Sénégal"),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _selectedPosition = point;
      _adresse = "Chargement...";
    });

    String adresse = await _getAdresse(point.latitude, point.longitude);
    String zone = _determinerZone(point.latitude, point.longitude);

    setState(() => _adresse = adresse);
    widget.onLocationSelected(point, adresse, zone);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Barre adresse
        Container(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          color: Colors.green.shade50,
          child: Row(
            children: [
              Icon(Icons.location_on, color: Colors.green.shade800, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: _loading
                    ? Row(children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.green),
                        ),
                        SizedBox(width: 8),
                        Text("Détection GPS en cours...",
                            style: TextStyle(
                                fontSize: 13, color: Colors.green.shade800)),
                      ])
                    : Text(
                        _adresse,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.green.shade900),
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
              IconButton(
                icon: Icon(Icons.my_location,
                    color: Colors.green.shade700, size: 20),
                onPressed: _detecterPosition,
                tooltip: "Ma position GPS",
                padding: EdgeInsets.zero,
                constraints: BoxConstraints(),
              ),
            ],
          ),
        ),

        // Carte OpenStreetMap
        SizedBox(
          height: 320,
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: LatLng(14.4974, -14.4524),
              initialZoom: 7,
              minZoom: 6,
              maxZoom: 18,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.semence_smart',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _selectedPosition,
                    width: 50,
                    height: 50,
                    child: Column(
                      children: [
                        Container(
                          padding: EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.green.shade700,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(Icons.agriculture,
                              color: Colors.white, size: 16),
                        ),
                        Container(
                          width: 2,
                          height: 8,
                          color: Colors.green.shade700,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Coordonnées GPS
        Container(
          padding: EdgeInsets.all(10),
          color: Colors.grey.shade100,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.gps_fixed, size: 14, color: Colors.grey.shade600),
              SizedBox(width: 6),
              Text(
                "${_selectedPosition.latitude.toStringAsFixed(4)}° N,  "
                "${_selectedPosition.longitude.abs().toStringAsFixed(4)}° O",
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}