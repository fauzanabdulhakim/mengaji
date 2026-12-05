class AppException implements Exception {
  final String message;
  final String? code;
  AppException(this.message, [this.code]);
  @override
  String toString() => code == null ? message : '[$code] $message';
}

class NetworkException extends AppException {
  NetworkException(String message) : super(message, 'NETWORK_ERROR');
}

class DatabaseException extends AppException {
  DatabaseException(String message) : super(message, 'DATABASE_ERROR');
}

class LocationException extends AppException {
  LocationException(String message) : super(message, 'LOCATION_ERROR');
}

class SensorException extends AppException {
  SensorException(String message) : super(message, 'SENSOR_ERROR');
}

class AudioException extends AppException {
  AudioException(String message) : super(message, 'AUDIO_ERROR');
}
