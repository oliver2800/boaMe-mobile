import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'e2e.dart';
import 'models.dart';
import 'volume_keys.dart';

/// App-wide state: session, location, preferences and the active emergency.
class AppState extends ChangeNotifier {
  AppState({ApiClient? client}) : api = client ?? ApiClient();

  final ApiClient api;

  User? user;
  String? token;
  bool booting = true;
  bool signingIn = false;

  Incident? activeIncident;

  double latitude = 5.6037;
  double longitude = -0.1870;
  double accuracy = 0;
  bool locationApprox = true;
  bool locating = false;
  bool locationDenied = false;

  /// True when the device location switch itself is off (not just permission).
  bool locationServiceDisabled = false;

  /// An alert sent without an exact fix, waiting for the citizen to switch
  /// location on so the real position can be attached to it.
  String? pendingLocationIncidentId;

  /// True when the last alert went out with an approximate position.
  bool locationUpgradePending = false;

  String locationLabel = 'Accra, Ghana';

  Map<String, List<String>> patterns = {
    'police': ['up', 'up', 'up'],
    'ambulance': ['down', 'down', 'down'],
    'fire': ['up', 'up', 'down'],
    'other': ['down', 'down', 'up'],
  };

  bool trainingMode = false;
  Map<String, bool> notifications = {
    'push': true,
    'sms': true,
    'sound': true,
    'email': false,
  };

  bool get isSignedIn => token != null && user != null;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('boame_token');
    final cachedUser = prefs.getString('boame_user');
    if (cachedUser != null) {
      try {
        user = User.fromJson(
          Map<String, dynamic>.from(jsonDecode(cachedUser) as Map),
        );
      } catch (_) {}
    }
    if (token != null) {
      api.token = token;
      try {
        user = await api.me();
        _applyUser(user!);
        await prefs.setString('boame_user', jsonEncode(user!.toJson()));
        try {
          activeIncident = await api.activeIncident();
        } catch (_) {}
      } on ApiException {
        await _clearSession(prefs);
      }
    }
    booting = false;
    notifyListeners();
    if (isSignedIn) {
      unawaited(refreshLocation());
      startLocationUpdates();
    }
  }

  void _applyUser(User value) {
    patterns = {...patterns, ...value.patterns};
    unawaited(VolumeKeyService.setPatterns(patterns));
    notifications = {
      ...notifications,
      ...value.notifications.map((k, v) => MapEntry(k, v == true)),
    };
    trainingMode = value.trainingMode;
  }

  Future<void> login(String email, String password) async {
    signingIn = true;
    notifyListeners();
    try {
      final data = await api.login(email.trim(), password);
      token = data['token']?.toString();
      api.token = token;
      user = User.fromJson(Map<String, dynamic>.from(data['user'] as Map));
      _applyUser(user!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('boame_token', token!);
      await prefs.setString('boame_user', jsonEncode(user!.toJson()));
      try {
        activeIncident = await api.activeIncident();
      } catch (_) {}
      unawaited(refreshLocation());
      startLocationUpdates();
    } finally {
      signingIn = false;
      notifyListeners();
    }
  }

  Future<void> register({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    String nationalId = '',
    XFile? idDocument,
  }) async {
    signingIn = true;
    notifyListeners();
    try {
      final data = await api.registerCitizen(
        firstName: firstName,
        lastName: lastName,
        email: email,
        phone: phone,
        nationalId: nationalId,
        password: password,
        idDocument: idDocument,
      );
      token = data['token']?.toString();
      api.token = token;
      user = User.fromJson(Map<String, dynamic>.from(data['user'] as Map));
      _applyUser(user!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('boame_token', token!);
      await prefs.setString('boame_user', jsonEncode(user!.toJson()));
      unawaited(refreshLocation());
      startLocationUpdates();
    } finally {
      signingIn = false;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await _clearSession(prefs);
    user = null;
    token = null;
    api.token = null;
    activeIncident = null;
    notifyListeners();
  }

  Future<void> _clearSession(SharedPreferences prefs) async {
    stopLocationUpdates();
    pendingLocationIncidentId = null;
    locationUpgradePending = false;
    await prefs.remove('boame_token');
    await prefs.remove('boame_user');
  }

  Future<void> refreshMe() async {
    if (token == null) return;
    try {
      user = await api.me();
      _applyUser(user!);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('boame_user', jsonEncode(user!.toJson()));
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateProfile({
    required String firstName,
    required String lastName,
    required String phone,
    String email = '',
    String nationalId = '',
  }) async {
    user = await api.updateProfile(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      email: email,
      nationalId: nationalId,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('boame_user', jsonEncode(user!.toJson()));
    notifyListeners();
  }

  Future<void> uploadProfilePhoto(XFile file) async {
    user = await api.uploadProfilePhoto(file);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('boame_user', jsonEncode(user!.toJson()));
    notifyListeners();
  }

  Future<void> changePassword({
    required String current,
    required String next,
  }) => api.changePassword(current: current, next: next);

  Future<void> refreshActive() async {
    if (token == null) return;
    try {
      activeIncident = await api.activeIncident();
      notifyListeners();
    } catch (_) {}
  }

  StreamSubscription<Position>? _locationSubscription;
  DateTime? _lastLocationAt;
  bool _upgradingLocation = false;

  bool get _locationStale =>
      _lastLocationAt == null ||
      DateTime.now().difference(_lastLocationAt!) > const Duration(seconds: 30);

  Future<void> refreshLocation({bool force = false}) async {
    if (locating && !force) return;
    locating = true;
    notifyListeners();
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      locationServiceDisabled = !serviceEnabled;
      if (!serviceEnabled) {
        locationDenied = true;
        locationApprox = true;
        locationLabel = 'Accra, Ghana (location off)';
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        locationDenied = true;
        locationApprox = true;
        locationLabel = 'Accra, Ghana (approximate)';
        return;
      }

      // Prefer a fresh high-accuracy fix, but fall back to the last known
      // position so an SOS is never blocked waiting for a GPS lock.
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }
      position ??= await Geolocator.getLastKnownPosition();

      if (position != null) {
        latitude = position.latitude;
        longitude = position.longitude;
        accuracy = position.accuracy;
        locationApprox = position.accuracy > 25;
        locationDenied = false;
        locationServiceDisabled = false;
        locationLabel = _describeLocation(latitude, longitude, position.accuracy);
        _lastLocationAt = DateTime.now();
      } else {
        locationApprox = true;
        locationLabel = 'Accra, Ghana (approximate)';
      }
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        latitude = last.latitude;
        longitude = last.longitude;
        accuracy = last.accuracy;
        locationApprox = true;
        locationLabel = _describeLocation(latitude, longitude, last.accuracy);
        _lastLocationAt = DateTime.now();
      } else {
        locationApprox = true;
        locationLabel = 'Accra, Ghana (approximate)';
      }
    } finally {
      locating = false;
      notifyListeners();
    }
  }

  /// Opens the device location switch. The app cannot enable location itself,
  /// so the citizen flips it in Settings and we pick up the fix on resume.
  Future<void> openDeviceLocationSettings() async {
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {}
  }

  /// After an alert went out without an exact fix, attach the real position to
  /// the same incident as soon as location comes back on.
  Future<void> upgradePendingLocation() async {
    final id = pendingLocationIncidentId;
    if (id == null || !isSignedIn || _upgradingLocation) return;
    _upgradingLocation = true;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      locationServiceDisabled = !serviceEnabled;
      if (!serviceEnabled) {
        notifyListeners();
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        notifyListeners();
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: Duration(seconds: 20),
        ),
      );
      latitude = position.latitude;
      longitude = position.longitude;
      accuracy = position.accuracy;
      locationApprox = position.accuracy > 25;
      locationDenied = false;
      locationLabel = _describeLocation(latitude, longitude, position.accuracy);
      _lastLocationAt = DateTime.now();
      // Clear before the network call so a failure cannot loop on retries.
      pendingLocationIncidentId = null;
      locationUpgradePending = false;
      notifyListeners();
      final updated = await api.updateIncidentLocation(
        id: id,
        lat: position.latitude,
        lng: position.longitude,
        accuracy: position.accuracy,
        // Replaces any "location off / approximate" note left on the alert.
        locationNote: locationLabel,
        // The exact fix travels sealed, so the server never learns it.
        envelope: await sealContent(
          description:
              activeIncident?.description ??
              defaultSosDescription(activeIncident?.category ?? 'other'),
          locationNote: locationLabel,
          lat: position.latitude,
          lng: position.longitude,
          accuracy: position.accuracy,
        ),
      );
      if (activeIncident?.id == updated.id) activeIncident = updated;
      notifyListeners();
    } catch (_) {
      // A failed upgrade never affects the alert that was already sent.
    } finally {
      _upgradingLocation = false;
    }
  }

  void startLocationUpdates() {
    _locationSubscription?.cancel();
    _locationSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).listen(
      (position) {
        latitude = position.latitude;
        longitude = position.longitude;
        accuracy = position.accuracy;
        locationApprox = position.accuracy > 25;
        locationDenied = false;
        locationLabel = _describeLocation(latitude, longitude, position.accuracy);
        _lastLocationAt = DateTime.now();
        notifyListeners();
        // Location came back on (quick-settings toggle, for example) after an
        // alert went out without an exact fix.
        if (pendingLocationIncidentId != null) {
          unawaited(upgradePendingLocation());
        }
      },
      onError: (_) {},
    );
  }

  void stopLocationUpdates() {
    _locationSubscription?.cancel();
    _locationSubscription = null;
  }

  @override
  void dispose() {
    stopLocationUpdates();
    super.dispose();
  }

  String _describeLocation(double lat, double lng, double acc) {
    final metres = acc.round();
    final area = _areaName(lat, lng);
    return metres > 0 ? '$area · ±${metres}m' : area;
  }

  String _areaName(double lat, double lng) {
    if (lat > 5.62 && lat < 5.70 && lng > -0.25 && lng < -0.14) {
      return 'Accra, Greater Accra';
    }
    if (lat > 6.6 && lat < 6.8 && lng > -1.7 && lng < -1.5) {
      return 'Kumasi, Ashanti';
    }
    if (lat > 4.9 && lat < 5.1 && lng > -1.9 && lng < -1.6) {
      return 'Cape Coast, Central';
    }
    return 'Your current area';
  }

  Future<void> setTrainingMode(bool value) async {
    trainingMode = value;
    notifyListeners();
    await persistSettings();
  }

  Future<void> setPattern(String category, List<String> sequence) async {
    patterns = {...patterns, category: sequence};
    notifyListeners();
    await persistSettings();
  }

  Future<void> setNotification(String key, bool value) async {
    notifications = {...notifications, key: value};
    notifyListeners();
    await persistSettings();
  }

  Future<void> persistSettings() async {
    if (user == null) return;
    try {
      final settings = Map<String, dynamic>.from(user!.settings);
      settings['training_mode'] = trainingMode;
      settings['sos_patterns'] = patterns;
      settings['notifications'] = notifications;
      user = await api.updateSettings(settings);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('boame_user', jsonEncode(user!.toJson()));
      notifyListeners();
    } catch (_) {
      // Preferences stay local if the network is unavailable.
    }
  }

  Future<Incident> raiseSOS({
    required String category,
    String description = 'Emergency alert raised from the BoaMe app.',
    String locationNote = '',
  }) async {
    // Grab the freshest possible fix before sending an SOS, but never let a
    // slow GPS lock delay the alert.
    if (_locationStale) {
      try {
        await refreshLocation(force: true).timeout(
          const Duration(seconds: 5),
        );
      } catch (_) {}
    }
    final incident = await api.createIncident(
      category: category,
      description: description,
      lat: latitude,
      lng: longitude,
      accuracy: accuracy,
      locationNote: locationNote,
      locationPending: locationServiceDisabled || accuracy <= 0,
      envelope: await sealContent(
        description: description,
        locationNote: locationNote,
        lat: latitude,
        lng: longitude,
        accuracy: accuracy,
      ),
      clientToken: ApiClient.newClientToken(),
    );
    activeIncident = incident;
    // Remember when the alert went out with an approximate position so the
    // exact fix can be attached once location is switched on.
    locationUpgradePending = locationServiceDisabled || locationApprox;
    pendingLocationIncidentId = locationUpgradePending ? incident.id : null;
    notifyListeners();
    return incident;
  }

  /// Publishes agency keys are cached for the session: they change rarely and
  /// an alert must not wait on an extra round trip.
  Map<String, String>? _agencyKeys;

  /// Seals incident content for the response agencies. Returns null when no
  /// agency key is published or the key lookup fails, in which case the alert
  /// still goes out with server-side encryption only. An SOS is never blocked.
  Future<Map<String, dynamic>?> sealContent({
    required String description,
    required String locationNote,
    required double lat,
    required double lng,
    required double accuracy,
  }) async {
    try {
      final keys = _agencyKeys ??= await api.agencyKeys();
      if (keys.isEmpty) return null;
      return await E2E.instance.seal(
        description: description,
        locationNote: locationNote,
        lat: lat,
        lng: lng,
        accuracy: accuracy,
        agencyKeys: keys,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Incident> refreshIncident(String id) async {
    final incident = await api.incident(id);
    if (incident.isActive) activeIncident = incident;
    if (!incident.isActive && activeIncident?.id == incident.id) {
      activeIncident = null;
    }
    notifyListeners();
    return incident;
  }

  Future<Incident> cancelIncident(String id) async {
    final incident = await api.cancelIncident(id);
    activeIncident = null;
    notifyListeners();
    return incident;
  }
}
