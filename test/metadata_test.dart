import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:health_kit_reporter/model/payload/metadata.dart';
import 'package:health_kit_reporter/model/payload/quantity.dart';

import 'fixtures.dart';

void main() {
  const json = {
    'HKTimeZone': 'Europe/Berlin',
    'HKWasUserEntered': true,
    'HKSyncVersion': 2,
    'HKAverageMETs': 3.5,
    'HKDateOfEarliestDataUsedForEstimate': {
      'timestamp': 1601065755.5,
      'iso8601': '2020-09-25T20:29:15Z'
    },
    'HKHeartRateEventThreshold': {'value': 120, 'unit': 'count/min'},
  };

  test('metadata_parses_every_value_kind', () {
    final sut = Metadata.fromJson(json);
    expect(sut['HKTimeZone'], const MetadataString('Europe/Berlin'));
    expect(sut['HKWasUserEntered'], const MetadataBool(true));
    expect(sut['HKSyncVersion'], const MetadataNumber(2));
    expect(sut['HKAverageMETs'], const MetadataNumber(3.5));
    expect(sut['HKDateOfEarliestDataUsedForEstimate'],
        const MetadataDate(1601065755.5));
    expect(sut['HKHeartRateEventThreshold'],
        const MetadataQuantity(120, 'count/min'));
    expect(sut['missing'], isNull);
  });

  test('metadata_date_is_seconds_since_1970', () {
    final date = Metadata.fromJson(json)['HKDateOfEarliestDataUsedForEstimate']
        as MetadataDate;
    expect(date.date.toUtc(), DateTime.utc(2020, 9, 25, 20, 29, 15, 500));
    expect(MetadataDate.fromDateTime(date.date), date);
  });

  test('metadata_date_reads_a_timestamp_an_iso8601_string_or_both', () {
    const dates = <(Map<String, dynamic>, num)>[
      ({'timestamp': 1626884800.5}, 1626884800.5),
      ({'iso8601': '2021-07-21T16:26:40Z'}, 1626884800),
      ({'iso8601': '2021-07-21T18:26:40+02:00'}, 1626884800),
      ({'iso8601': '2021-07-21T16:26:40.500Z'}, 1626884800.5),
      ({'iso8601': '2021-07-21T16:26:40z'}, 1626884800),
      ({'iso8601': '2021-07-21T18:26:40+0200'}, 1626884800),
      ({'iso8601': '2021-07-21T18:26:40+02'}, 1626884800),
      (
        {'timestamp': 1626884800.5, 'iso8601': '2021-07-21T16:26:40Z'},
        1626884800.5
      ),
      // The timestamp wins and the string is not read
      (
        {'timestamp': 1626884800, 'iso8601': '1999-01-01T00:00:00Z'},
        1626884800
      ),
      ({'timestamp': 1626884800, 'iso8601': 'yesterday'}, 1626884800),
    ];
    for (final (json, timestamp) in dates) {
      expect(MetadataValue.fromJson(json), MetadataDate(timestamp),
          reason: '$json');
    }
  });

  test('metadata_date_writes_a_timestamp_and_an_iso8601_string', () {
    const dates = <(num, String)>[
      (1626884800, '2021-07-21T16:26:40Z'),
      // The string carries whole seconds; the timestamp keeps the fraction
      (1626884800.5, '2021-07-21T16:26:40Z'),
      (1626884801.7, '2021-07-21T16:26:41Z'),
      (0, '1970-01-01T00:00:00Z'),
      (-0.5, '1969-12-31T23:59:59Z'),
      // Rounded to the millisecond first, as the library does
      (1626884800.9999, '2021-07-21T16:26:41Z'),
      (-0.0001, '1970-01-01T00:00:00Z'),
      (-62135596800, '0001-01-01T00:00:00Z'),
      (253402300799, '9999-12-31T23:59:59Z'),
    ];
    for (final (timestamp, iso8601) in dates) {
      expect(MetadataDate(timestamp).json,
          {'timestamp': timestamp, 'iso8601': iso8601});
    }
  });

  test('metadata_date_that_is_not_finite_writes_only_the_timestamp', () {
    expect(const MetadataDate(double.infinity).json,
        {'timestamp': double.infinity});
    expect(const MetadataDate(double.negativeInfinity).json,
        {'timestamp': double.negativeInfinity});
    expect(const MetadataDate(double.nan).json.keys, ['timestamp']);
    // As the library encodes a date that isn't finite
    expect(MetadataValue.fromJson({'timestamp': 'Infinity'}),
        const MetadataDate(double.infinity));
  });

  test('metadata_date_outside_the_years_1_to_9999_writes_only_the_timestamp',
      () {
    for (final num timestamp in [
      253402300800,
      -62135596801,
      8.64e12 + 1,
      1e15,
      1e300,
      -1e300
    ]) {
      expect(MetadataDate(timestamp).json, {'timestamp': timestamp});
    }
  });

  test('metadata_date_read_from_an_iso8601_string_is_sent_with_a_timestamp',
      () {
    final sut = Metadata.fromJson({
      'date': {'iso8601': '2021-07-21T18:26:40.500+02:00'}
    });
    expect(sut.map, {
      'date': {'timestamp': 1626884800.5, 'iso8601': '2021-07-21T16:26:40Z'}
    });
  });

  test('metadata_rejects_dates_of_no_form', () {
    for (final json in <Map<String, dynamic>>[
      {'iso8601': 'yesterday'},
      {'iso8601': '2021-07-21'},
      {'iso8601': '2021-07-21T16:26:40'},
      {'iso8601': '2021-07-21T16:26Z'},
      {'iso8601': '20210721T162640Z'},
      {'iso8601': '2021-07-21T16:26:40,5Z'},
      <String, dynamic>{},
      {'iso8601': 1626884800},
      {'iso8601': null},
      {'timestamp': 1626884800, 'unit': 's'},
      {'iso8601': '2021-07-21T16:26:40Z', 'unit': 's'},
      {'timestamp': 1626884800, 'iso8601': '2021-07-21T16:26:40Z', 'unit': 's'},
    ]) {
      expect(() => MetadataValue.fromJson(json), throwsFormatException,
          reason: '$json');
    }
  });

  test('metadata_round_trips_in_the_same_flat_shape', () {
    final sut = Metadata.fromJson(json);
    expect(sut.map, json);
    expect(Metadata.fromJson(jsonDecode(jsonEncode(sut.map))), sut);
  });

  test('metadata_round_trips_through_a_sample', () {
    final sut = Quantity.fromJson(quantityJson(metadata: json));
    expect(sut.harmonized.metadata, Metadata.fromJson(json));
    final sent = sut.parsed()['quantity']['harmonized']['metadata'];
    expect(sent, json);
  });

  test('metadata_is_optional', () {
    final sut = Quantity.fromJson(quantityJson());
    expect(sut.harmonized.metadata, isNull);
    expect(sut.map['harmonized']['metadata'], isNull);
  });

  test('metadata_rejects_the_old_nested_shape', () {
    expect(
        () => Metadata.fromJson({
              'string': {
                'dictionary': {'HKTimeZone': 'Europe/Berlin'}
              }
            }),
        throwsFormatException);
  });

  test('metadata_values_compare_hash_and_print_by_value', () {
    const values = <(MetadataValue, String)>[
      (MetadataString('a'), 'MetadataString(a)'),
      (MetadataNumber(1), 'MetadataNumber(1)'),
      (MetadataBool(true), 'MetadataBool(true)'),
      (MetadataDate(1601065755.5), 'MetadataDate(1601065755.5)'),
      (MetadataQuantity(120, 'count/min'), 'MetadataQuantity(120 count/min)'),
    ];
    for (final (sut, printed) in values) {
      final copy = MetadataValue.fromJson(sut.json);
      expect(copy, sut);
      expect(copy.hashCode, sut.hashCode);
      expect(sut.toString(), printed);
      expect(values.where((other) => other.$1 == sut), hasLength(1));
    }
  });

  test('metadata_compares_hashes_and_prints_by_its_values', () {
    final sut = Metadata.fromJson(json);
    final same = Metadata.fromJson(Map<String, dynamic>.from(json));
    expect(same, sut);
    expect(same.hashCode, sut.hashCode);
    expect(Metadata.fromJson({'HKTimeZone': 'UTC'}), isNot(sut));
    expect(const Metadata({'a': MetadataBool(false)}).toString(),
        'Metadata({a: MetadataBool(false)})');
  });

  test('metadata_rejects_values_of_no_kind', () {
    expect(() => MetadataValue.fromJson(null), throwsFormatException);
    expect(() => MetadataValue.fromJson([1]), throwsFormatException);
    expect(() => MetadataValue.fromJson({'value': 1}), throwsFormatException);
  });
}
