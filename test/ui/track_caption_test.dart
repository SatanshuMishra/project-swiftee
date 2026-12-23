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
}
