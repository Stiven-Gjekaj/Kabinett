import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kabinett/data/gallery_client.dart';
import 'package:kabinett_core/kabinett_core.dart';

import 'app_support.dart';

void main() {
  (GalleryClient, Answers) client(Map<String, LookupResponse> answers) {
    final net = Answers((request) => answers['${request.uri}']!);
    return (GalleryClient(net, File('not-there')), net);
  }

  LookupResponse to(String address) =>
      LookupResponse(302, Uint8List(0), headers: {'location': address});
  LookupResponse status(int code) => LookupResponse(code, Uint8List(0));
  final start = Uri.parse('https://a.example.com/1');

  test('a link can go to another https address', () async {
    final (gallery, net) = client({
      '$start': to('/2'),
      'https://a.example.com/2': to('https://b.example.com/3'),
      'https://b.example.com/3': LookupResponse(200, utf8.encode('text')),
    });
    expect(await gallery.fromLink(start), 'text');
    expect(net.asked, hasLength(3));
  });

  test('a link does not go to an address that is not public', () async {
    for (final address in [
      'http://b.example.com/3',
      'https://localhost/3',
      'https://192.168.1.1/3',
      'https://me@b.example.com/3',
    ]) {
      final (gallery, net) = client({'$start': to(address)});
      await expectLater(
        gallery.fromLink(start),
        throwsA(
          isA<LookupException>().having(
            (e) => e.problem,
            'problem',
            LookupProblem.refused,
          ),
        ),
        reason: address,
      );
      expect(net.asked, [start]);
    }
  });

  test('a link in a circle stops', () async {
    final (gallery, net) = client({'$start': to('$start')});
    await expectLater(gallery.fromLink(start), throwsA(isA<LookupException>()));
    expect(net.asked, hasLength(4));
  });

  test('only a missing network is offline', () async {
    for (final (code, problem) in [
      (404, LookupProblem.notFound),
      (429, LookupProblem.busy),
      (503, LookupProblem.busy),
      (500, LookupProblem.badAnswer),
      (302, LookupProblem.badAnswer),
    ]) {
      final (gallery, _) = client({'$start': status(code)});
      await expectLater(
        gallery.fromLink(start),
        throwsA(
          isA<LookupException>().having((e) => e.problem, 'problem', problem),
        ),
        reason: '$code',
      );
    }
  });
}
