import 'deleted_object.dart';
import 'sample.dart';

/// Result of [HealthKitReporter.queryAnchor]: the changes since the anchor
/// passed in and the [newAnchor] to pass to the next query
/// to receive only the changes after them.
///
class AnchoredQueryResult {
  const AnchoredQueryResult({
    required this.samples,
    required this.deletedObjects,
    this.newAnchor,
  });

  /// Samples added since the anchor
  final List<Sample> samples;

  /// Objects deleted since the anchor; they carry only their uuid
  final List<DeletedObject> deletedObjects;

  /// Base64 string; persist it as is
  final String? newAnchor;
}
