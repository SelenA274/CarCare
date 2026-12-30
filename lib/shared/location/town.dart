import 'geo_point.dart';

/// A town with its centre (OpenStreetMap).
class Town {
  const Town({required this.name, required this.centre});

  /// In Hebrew, as in the dataset.
  final String name;
  final GeoPoint centre;
}

extension TownList on List<Town> {
  /// Towns whose name contains [query]. Spaces, hyphens and quotation marks
  /// do not matter.
  List<Town> matching(String query) {
    final wanted = _plain(query);
    if (wanted.isEmpty) return this;
    return [
      for (final town in this)
        if (_plain(town.name).contains(wanted)) town,
    ];
  }

  static String _plain(String text) =>
      text.replaceAll(RegExp('[\\s\\-–־\'"׳״’().]+'), '');
}
