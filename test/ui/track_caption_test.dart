import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/data/catalog/catalogue_json.dart';
import 'package:swiftie_quiz/data/catalog/catalogue_store.dart';
import 'package:swiftie_quiz/domain/engine/catalogue_rules.dart';
import 'package:swiftie_quiz/domain/models/catalogue.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
import 'package:swiftie_quiz/ui/screens/game_screen.dart';

import '../fixtures/catalogue_fixture.dart';

final RegExp _trackNumber = RegExp(r' · track \d+$');

void main() {
  test('every bundled caption numbers a song on an album of its era', () {
    final catalogue = buildCatalogue(
      decodeCatalogue(File(bundledCataloguePath).readAsStringSync()),
    );
    final releases = {
      for (final release in catalogue.sources) release.id: release,
    };
    expect(catalogue.allTracks, hasLength(420));

    for (final track in catalogue.allTracks) {
      final caption = trackCaption(catalogue, track);
      if (!_trackNumber.hasMatch(caption)) {
        continue;
      }
      final release = releases[track.album.id]!;
      final eraName = catalogue.eraOfTrack(track)!.eraName.toLowerCase();
      final reason = '${track.title} on ${release.title} reads $caption';
      expect(release.kind, ReleaseKind.album, reason: reason);
      expect(
        release.title.toLowerCase().replaceAll('’', "'"),
        startsWith(eraName),
        reason: reason,
      );
      expect(
        release.title,
        isNot(
          anyOf(
            'Speak Now World Tour Live',
            startsWith('folklore: the long pond studio sessions'),
          ),
        ),
        reason: reason,
      );
    }

    List<String> captionsOf(String title, {int? album}) => [
      for (final track in catalogue.allTracks)
        if (track.title == title && (album == null || track.album.id == album))
          trackCaption(catalogue, track),
    ];

    expect(captionsOf('Anti-Hero', album: 373565267), ['Midnights']);
    expect(captionsOf('Anti-Hero', album: 368474187), ['Midnights · track 3']);
    expect(captionsOf('Ronan'), ['Red']);
    expect(captionsOf('Speak Now (Live/2011)'), ['Speak Now · Live/2011']);
    expect(captionsOf('Cruel Summer'), ['Lover · track 2']);
    expect(captionsOf('The Black Dog'), [endsWith(' · track 17')]);
    expect([
      for (final track in catalogue.allTracks)
        if (track.title.startsWith('Karma')) trackCaption(catalogue, track),
    ], unorderedEquals([endsWith(' · track 11'), endsWith(' · track 23')]));
  });

  test('a new era numbers its own album and editions only', () {
    final catalogue = buildCatalogue([
      rawRelease(1, 'Orange', '2027-01-08', [
        rawTrack(101, 'Peel'),
        rawTrack(102, 'Zest'),
        rawTrack(103, 'Pith'),
        rawTrack(104, 'Rind'),
        rawTrack(105, 'Grove'),
      ]),
      rawRelease(2, 'Orange (Deluxe)', '2027-03-12', [
        rawTrack(201, 'Peel', isrc: 'ISRC101'),
        rawTrack(202, 'Zest', isrc: 'ISRC102'),
        rawTrack(203, 'Pith', isrc: 'ISRC103'),
        rawTrack(204, 'Rind', isrc: 'ISRC104'),
        rawTrack(205, 'Grove', isrc: 'ISRC105'),
        rawTrack(206, 'Segment', isrc: 'ISRC206'),
        rawTrack(207, 'Marmalade'),
      ]),
      rawRelease(3, 'Rind', '2027-04-02', [
        rawTrack(301, 'Rind', isrc: 'ISRC104'),
        rawTrack(302, 'Rind (Acoustic Version)'),
      ], kind: ReleaseKind.single),
      rawRelease(4, 'Stadium Nights Live', '2027-09-17', [
        rawTrack(401, 'Floodlight'),
        rawTrack(402, 'Encore Road'),
        rawTrack(403, 'Last Train Home'),
        rawTrack(404, 'Confetti'),
        rawTrack(405, 'Curfew'),
      ]),
      rawRelease(5, 'Orange (Live From Wembley)', '2027-11-05', [
        rawTrack(501, 'Grove (Live From Wembley)'),
        rawTrack(502, 'Peel (Live From Wembley)'),
        rawTrack(503, 'Zest (Live From Wembley)'),
      ]),
      rawRelease(6, 'Stadium Nights Live (Deluxe)', '2027-12-03', [
        rawTrack(601, 'Floodlight', isrc: 'ISRC401'),
        rawTrack(602, 'Encore Road', isrc: 'ISRC402'),
        rawTrack(603, 'Last Train Home', isrc: 'ISRC403'),
        rawTrack(604, 'Confetti', isrc: 'ISRC404'),
        rawTrack(605, 'Curfew', isrc: 'ISRC405'),
        rawTrack(606, 'Floodlight Reprise'),
      ]),
    ]);

    String captionOf(String title) => trackCaption(
      catalogue,
      catalogue.allTracks.singleWhere((Track track) => track.title == title),
    );

    expect(captionOf('Rind'), 'Orange · track 4');
    expect(captionOf('Marmalade'), 'Orange · track 7');
    expect(captionOf('Rind (Acoustic Version)'), 'Orange');
    expect(captionOf('Encore Road'), 'Stadium Nights Live · track 2');
    expect(captionOf('Grove (Live From Wembley)'), 'Orange');
    expect(captionOf('Peel (Live From Wembley)'), 'Orange');
    expect(captionOf('Floodlight Reprise'), 'Stadium Nights Live · track 6');
  });

  test('a live album that starts its own era numbers it and its editions', () {
    final catalogue = buildCatalogue([
      rawRelease(7, 'Midnight Sun (Live At The Bowl)', '2028-02-04', [
        rawTrack(701, 'Ember'),
        rawTrack(702, 'Tide'),
        rawTrack(703, 'Lantern'),
        rawTrack(704, 'Harbour'),
        rawTrack(705, 'Dawn'),
      ]),
      rawRelease(8, 'Midnight Sun (Live At The Bowl) (Deluxe)', '2028-04-07', [
        rawTrack(801, 'Ember', isrc: 'ISRC701'),
        rawTrack(802, 'Tide', isrc: 'ISRC702'),
        rawTrack(803, 'Lantern', isrc: 'ISRC703'),
        rawTrack(804, 'Harbour', isrc: 'ISRC704'),
        rawTrack(805, 'Dawn', isrc: 'ISRC705'),
        rawTrack(806, 'Afterglow'),
      ]),
      rawRelease(12, 'Midnight Sun (Live From Paris)', '2028-09-01', [
        rawTrack(1201, 'Dawn (Live From Paris)'),
        rawTrack(1202, 'Ember (Live From Paris)'),
        rawTrack(1203, 'Tide (Live From Paris)'),
      ]),
    ]);

    String captionOf(String title) => trackCaption(
      catalogue,
      catalogue.allTracks.singleWhere((Track track) => track.title == title),
    );

    expect(captionOf('Tide'), 'Midnight Sun · track 2');
    expect(captionOf('Afterglow'), 'Midnight Sun · track 6');
    expect(captionOf('Dawn (Live From Paris)'), 'Midnight Sun');
    expect(captionOf('Ember (Live From Paris)'), 'Midnight Sun');
    expect(captionOf('Tide (Live From Paris)'), 'Midnight Sun');
  });

  test(
    'a live-founded era numbers editions that add words to its live name',
    () {
      final catalogue = buildCatalogue([
        rawRelease(13, 'Night Swim: Live At The Pier', '2029-02-02', [
          rawTrack(1301, 'Undertow'),
          rawTrack(1302, 'Brine'),
          rawTrack(1303, 'Jetty'),
          rawTrack(1304, 'Buoy'),
          rawTrack(1305, 'Tidepool'),
        ]),
        rawRelease(14, 'Night Swim: Live At The Pier (Deluxe)', '2029-03-02', [
          rawTrack(1401, 'Undertow', isrc: 'ISRC1301'),
          rawTrack(1402, 'Brine', isrc: 'ISRC1302'),
          rawTrack(1403, 'Jetty', isrc: 'ISRC1303'),
          rawTrack(1404, 'Buoy', isrc: 'ISRC1304'),
          rawTrack(1405, 'Tidepool', isrc: 'ISRC1305'),
          rawTrack(1406, 'Riptide'),
        ]),
        rawRelease(
          15,
          'Night Swim (Live At The Pier - Deluxe Edition)',
          '2029-04-06',
          [
            rawTrack(1501, 'Undertow', isrc: 'ISRC1301'),
            rawTrack(1502, 'Brine', isrc: 'ISRC1302'),
            rawTrack(1503, 'Jetty', isrc: 'ISRC1303'),
            rawTrack(1504, 'Buoy', isrc: 'ISRC1304'),
            rawTrack(1505, 'Tidepool', isrc: 'ISRC1305'),
            rawTrack(1506, 'Riptide', isrc: 'ISRC1406'),
            rawTrack(1507, 'Kelp'),
          ],
        ),
        rawRelease(
          16,
          'Night Swim: Live At The Pier [Platinum Edition]',
          '2029-05-04',
          [
            rawTrack(1601, 'Undertow', isrc: 'ISRC1301'),
            rawTrack(1602, 'Brine', isrc: 'ISRC1302'),
            rawTrack(1603, 'Jetty', isrc: 'ISRC1303'),
            rawTrack(1604, 'Buoy', isrc: 'ISRC1304'),
            rawTrack(1605, 'Tidepool', isrc: 'ISRC1305'),
            rawTrack(1606, 'Riptide', isrc: 'ISRC1406'),
            rawTrack(1607, 'Kelp', isrc: 'ISRC1507'),
            rawTrack(1608, 'Lighthouse Keeper'),
          ],
        ),
        rawRelease(17, 'Night Swim: Live From Lisbon (Deluxe)', '2029-09-07', [
          rawTrack(1701, 'Jetty (Live From Lisbon)'),
          rawTrack(1702, 'Undertow (Live From Lisbon)'),
        ]),
      ]);

      String captionOf(String title) => trackCaption(
        catalogue,
        catalogue.allTracks.singleWhere((Track track) => track.title == title),
      );

      expect(captionOf('Brine'), 'Night Swim · track 2');
      expect(captionOf('Riptide'), 'Night Swim · track 6');
      expect(captionOf('Kelp'), 'Night Swim · track 7');
      expect(captionOf('Lighthouse Keeper'), 'Night Swim · track 8');
      expect(captionOf('Jetty (Live From Lisbon)'), 'Night Swim');
      expect(captionOf('Undertow (Live From Lisbon)'), 'Night Swim');
    },
  );

  test('a live-founded era numbers only releases of its own recordings', () {
    final catalogue = buildCatalogue([
      rawRelease(18, 'Stadium Lights (Live)', '2030-02-01', [
        rawTrack(1801, 'Flare'),
        rawTrack(1802, 'Chorus Line'),
        rawTrack(1803, 'Lantern Row'),
        rawTrack(1804, 'Harbour Lights'),
        rawTrack(1805, 'Daybreak'),
      ]),
      rawRelease(19, 'Stadium Lights (Live) (Deluxe)', '2030-03-01', [
        rawTrack(1901, 'Flare', isrc: 'ISRC1801'),
        rawTrack(1902, 'Chorus Line', isrc: 'ISRC1802'),
        rawTrack(1903, 'Lantern Row', isrc: 'ISRC1803'),
        rawTrack(1904, 'Harbour Lights', isrc: 'ISRC1804'),
        rawTrack(1905, 'Daybreak', isrc: 'ISRC1805'),
        rawTrack(1906, 'Afterlight'),
      ]),
      rawRelease(20, 'Stadium Lights - Live (Paris)', '2030-05-03', [
        rawTrack(2001, 'Daybreak (Live From Paris)'),
        rawTrack(2002, 'Flare (Live From Paris)'),
      ]),
      rawRelease(21, 'Stadium Lights (Live: In Lisbon)', '2030-06-07', [
        rawTrack(2101, 'Chorus Line (Live In Lisbon)'),
      ]),
      rawRelease(22, 'Stadium Lights (Oslo) [Live]', '2030-07-05', [
        rawTrack(2201, 'Harbour Lights (Live In Oslo)'),
      ]),
      rawRelease(23, 'Stadium Lights (Live) - Rome', '2030-08-02', [
        rawTrack(2301, 'Flare (Live In Rome)'),
        rawTrack(2302, 'Chorus Line (Live In Rome)'),
        rawTrack(2303, 'Lantern Row (Live In Rome)'),
        rawTrack(2304, 'Harbour Lights (Live In Rome)'),
        rawTrack(2305, 'Daybreak (Live In Rome)'),
      ]),
    ]);

    String captionOf(String title) => trackCaption(
      catalogue,
      catalogue.allTracks.singleWhere((Track track) => track.title == title),
    );

    expect(captionOf('Chorus Line'), 'Stadium Lights · track 2');
    expect(captionOf('Afterlight'), 'Stadium Lights · track 6');
    expect(captionOf('Daybreak (Live From Paris)'), 'Stadium Lights');
    expect(captionOf('Flare (Live From Paris)'), 'Stadium Lights');
    expect(captionOf('Chorus Line (Live In Lisbon)'), 'Stadium Lights');
    expect(captionOf('Harbour Lights (Live In Oslo)'), 'Stadium Lights');
    expect(captionOf('Flare (Live In Rome)'), 'Stadium Lights');
    expect(captionOf('Daybreak (Live In Rome)'), 'Stadium Lights');
  });

  test('a live edition of an era named with a live word has no number', () {
    final catalogue = buildCatalogue([
      rawRelease(9, 'Live Wire', '2028-06-02', [
        rawTrack(901, 'Spark'),
        rawTrack(902, 'Coil'),
        rawTrack(903, 'Fuse'),
        rawTrack(904, 'Volt'),
        rawTrack(905, 'Arc'),
      ]),
      rawRelease(10, 'Live Wire (Live From Wembley)', '2028-08-04', [
        rawTrack(1001, 'Arc (Live From Wembley)'),
        rawTrack(1002, 'Spark (Live From Wembley)'),
        rawTrack(1003, 'Volt (Live From Wembley)'),
      ]),
      rawRelease(11, 'Live Wire (Deluxe)', '2028-10-06', [
        rawTrack(1101, 'Spark', isrc: 'ISRC901'),
        rawTrack(1102, 'Coil', isrc: 'ISRC902'),
        rawTrack(1103, 'Fuse', isrc: 'ISRC903'),
        rawTrack(1104, 'Volt', isrc: 'ISRC904'),
        rawTrack(1105, 'Arc', isrc: 'ISRC905'),
        rawTrack(1106, 'Filament'),
      ]),
    ]);

    String captionOf(String title) => trackCaption(
      catalogue,
      catalogue.allTracks.singleWhere((Track track) => track.title == title),
    );

    expect(captionOf('Arc'), 'Live Wire · track 5');
    expect(captionOf('Filament'), 'Live Wire · track 6');
    expect(captionOf('Arc (Live From Wembley)'), 'Live Wire');
    expect(captionOf('Spark (Live From Wembley)'), 'Live Wire');
    expect(captionOf('Volt (Live From Wembley)'), 'Live Wire');
  });
}
