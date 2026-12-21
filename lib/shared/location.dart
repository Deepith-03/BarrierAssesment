import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:geolocator/geolocator.dart';

import '../data/repository.dart';

final deviceLocation = Provider(
  (ref) => DeviceLocation(GeolocatorPlatform.instance),
);
final assessmentLocation = ChangeNotifierProvider(
  (ref) => AssessmentLocation(ref.watch(deviceLocation)),
);

class DeviceLocation {
  DeviceLocation(this.platform);

  final GeolocatorPlatform platform;
  Future<void>? _permissionRequest;

  Future<void> authorize({required bool prompt}) async {
    if (!await platform.isLocationServiceEnabled()) {
      throw const LocationServiceDisabledException();
    }
    if (_permissionRequest case final pending?) return pending;
    var permission = await platform.checkPermission();
    if (_permissionRequest case final pending?) return pending;
    if (permission == LocationPermission.denied && prompt) {
      final request = () async {
        permission = await platform.requestPermission();
        _checkPermission(permission);
      }();
      _permissionRequest = request;
      try {
        await request;
      } finally {
        _permissionRequest = null;
      }
      return;
    }
    _checkPermission(permission);
  }

  void _checkPermission(LocationPermission permission) {
    if (permission == LocationPermission.deniedForever) {
      throw const _LocationAccess(
        'Allow location access in your app settings, then retry.',
      );
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const _LocationAccess(
        'Location permission is required. Allow access and retry.',
      );
    }
  }

  Future<GpsFix> capture() async {
    await authorize(prompt: true);
    return _fix(
      await platform.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      ),
    );
  }

  Stream<GpsFix> track() => platform
      .getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 8,
        ),
      )
      .map(_fix);

  GpsFix _fix(Position position) => GpsFix(
    position.latitude,
    position.longitude,
    position.accuracy,
    position.timestamp,
  );
}

class _LocationAccess implements Exception {
  const _LocationAccess(this.message);
  final String message;
}

String locationError(Object error) => switch (error) {
  _LocationAccess(:final message) => message,
  LocationServiceDisabledException() =>
    'Turn on device location services, then retry.',
  PermissionDeniedException() =>
    'Location access was denied. Check your app settings and retry.',
  TimeoutException() =>
    'GPS timed out after 20 seconds. Move to an open area and retry.',
  _ => 'Location is unavailable. Try again.',
};

class AssessmentLocation extends ChangeNotifier with WidgetsBindingObserver {
  AssessmentLocation(this.device) {
    WidgetsBinding.instance.addObserver(this);
  }

  final DeviceLocation device;
  bool _foreground =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool _prompt = true;
  String? _assessment;
  int _generation = 0;
  StreamSubscription<GpsFix>? _subscription;
  Timer? _firstFixTimeout;
  Future<void> _stopped = Future.value();
  GpsFix? fix;
  String? error;

  void select(String? assessment) {
    if (_assessment == assessment) return;
    _assessment = assessment;
    _prompt = true;
    _restart();
  }

  void retry() {
    _prompt = true;
    _restart();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    _restart();
  }

  void _stop() {
    _firstFixTimeout?.cancel();
    _generation++;
    if (_subscription case final subscription?) {
      _stopped = subscription.cancel();
      _subscription = null;
    }
  }

  void _restart() {
    _stop();
    fix = null;
    error = null;
    final generation = _generation;
    // Router and repository listeners may run while Flutter builds a route.
    unawaited(
      Future.microtask(() async {
        if (generation != _generation) return;
        notifyListeners();
        if (!_foreground || _assessment == null) return;
        try {
          await _stopped;
          if (generation != _generation) return;
          final prompt = _prompt;
          _prompt = false;
          await device.authorize(prompt: prompt);
          if (generation != _generation) return;
          // Stationary officers may receive no movement updates after a fix.
          // Only time out the initial search and keep listening for recovery.
          _firstFixTimeout = Timer(const Duration(seconds: 20), () {
            if (generation != _generation || fix != null) return;
            error = 'No GPS signal yet. Move to an open area or retry.';
            notifyListeners();
          });
          _subscription = device.track().listen(
            (position) {
              if (generation != _generation) return;
              _firstFixTimeout?.cancel();
              fix = position;
              error = null;
              notifyListeners();
            },
            onError: (Object failure) {
              if (generation != _generation) return;
              _stop();
              fix = null;
              error = locationError(failure);
              notifyListeners();
            },
          );
        } catch (failure) {
          if (generation != _generation) return;
          error = locationError(failure);
          notifyListeners();
        }
      }),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    super.dispose();
  }
}
