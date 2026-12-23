import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/shared/social_embed/social_link.dart';
import 'package:prism_plurality/shared/social_embed/social_link_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('page meta tags, oEmbed text and Bluesky ids', () {
    const html = '''<html><head><title>Fallback &amp; title</title>
      <meta property="og:title" content="A &quot;great&quot; clip">
      <meta content='https://cdn.example.com/t.jpg' property='og:image'>
      <meta name="description" content="About it"></head></html>''';
    final m = parsePageMeta(html);
    expect(m['og:title'], 'A "great" clip');
    expect(m['og:image'], 'https://cdn.example.com/t.jpg');
    expect(m['description'], 'About it');
    expect(m['title'], 'Fallback & title');
    expect(oembedText('<blockquote><p lang="en">Hello<br>world &amp; more</p>&mdash; A</blockquote>'), 'Hello\nworld & more');
    expect(blueskyDid('<blockquote data-bluesky-uri="at://did:plc:abc123/app.bsky.feed.post/3k"></blockquote>'), 'did:plc:abc123');
  });

  test('follows a TikTok short link, reads its oEmbed and caches it', () async {
    var calls = 0;
    final client = MockClient((req) async {
      calls++;
      if (req.url.host == 'vm.tiktok.com') {
        return http.Response('', 301, headers: {'location': 'https://www.tiktok.com/@sample/video/7312345678901234567?x=1'});
      }
      if (req.url.path == '/oembed') {
        expect(req.url.queryParameters['url'], contains('/video/7312345678901234567'));
        return http.Response(
          jsonEncode({'title': 'Sample dance', 'author_name': 'sample', 'thumbnail_url': 'https://p.example/t.jpg'}),
          200,
        );
      }
      return http.Response('', 200);
    });
    final s = SocialLinkService(client: client, allowNetwork: true);
    final r = await s.resolve('https://vm.tiktok.com/ZMabc/');
    expect(r.link.site, SocialSite.tiktok);
    expect(r.link.canEmbed, isTrue);
    expect(r.link.url, 'https://vm.tiktok.com/ZMabc/');
    expect(r.info.title, 'Sample dance');
    expect(r.info.author, 'sample');
    final before = calls;
    final again = await s.resolve('https://vm.tiktok.com/ZMabc/');
    expect(again.info.title, 'Sample dance');
    expect(calls, before, reason: 'served from the cache');

    // A fresh service reads the saved cache without the network.
    final offline = SocialLinkService(client: MockClient((_) async => throw Exception('no network')), allowNetwork: false);
    final cached = await offline.resolve('https://vm.tiktok.com/ZMabc/');
    expect(cached.info.title, 'Sample dance');
    expect(cached.link.canEmbed, isTrue);
  });

  test('Bluesky posts get their embed from the oEmbed snippet', () async {
    final s = SocialLinkService(
      client: MockClient(
        (req) async => http.Response(
          jsonEncode({
            'author_name': 'Someone',
            'html': '<blockquote data-bluesky-uri="at://did:plc:xyz/app.bsky.feed.post/3kq"><p>Hi there</p></blockquote>',
          }),
          200,
        ),
      ),
      allowNetwork: true,
    );
    final r = await s.resolve('https://bsky.app/profile/someone.bsky.social/post/3kq');
    expect(r.link.embedUrl, 'https://embed.bsky.app/embed/did:plc:xyz/app.bsky.feed.post/3kq');
    expect(r.info.description, 'Hi there');
  });

  test('other pages fall back to their meta tags; failures still return the link', () async {
    final s = SocialLinkService(
      client: MockClient((req) async {
        if (req.url.host == 'broken.example') throw Exception('down');
        return http.Response(
          '<meta property="og:title" content="Article"><meta property="og:image" content="/img.png">'
          '<meta property="og:video" content="https://v.example/clip.mp4">',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        );
      }),
      allowNetwork: true,
    );
    final r = await s.resolve('https://news.example/a/b');
    expect(r.info.title, 'Article');
    expect(r.info.thumbnail, 'https://news.example/img.png');
    expect(r.info.videoUrl, 'https://v.example/clip.mp4');
    final bad = await s.resolve('https://broken.example/x');
    expect(bad.info.isEmpty, isTrue);
    expect(bad.link.url, 'https://broken.example/x');
  });

  test('nothing is fetched when the network is off (tests)', () async {
    final s = SocialLinkService(client: MockClient((_) async => fail('should not fetch')));
    final r = await s.resolve('https://www.youtube.com/watch?v=dQw4w9WgXcQ');
    expect(r.link.canEmbed, isTrue);
    expect(r.info.isEmpty, isTrue);
  });
}
