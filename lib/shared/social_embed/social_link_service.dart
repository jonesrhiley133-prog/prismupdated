import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:prism_plurality/shared/social_embed/social_link.dart';

/// What Prism knows about a shared link: where it really goes, and the
/// title, author and picture to show before it's played.
@immutable
class LinkInfo {
  const LinkInfo({
    required this.url,
    this.resolvedUrl,
    this.title,
    this.author,
    this.thumbnail,
    this.siteName,
    this.description,
    this.embedUrl,
    this.videoUrl,
    this.fetchedAt,
  });

  final String url;
  final String? resolvedUrl;
  final String? title;
  final String? author;
  final String? thumbnail;
  final String? siteName;
  final String? description;

  /// An embed address found while looking the link up (Bluesky).
  final String? embedUrl;

  /// A playable video file the page points at (og:video).
  final String? videoUrl;
  final DateTime? fetchedAt;

  bool get isEmpty =>
      title == null &&
      author == null &&
      thumbnail == null &&
      description == null;

  Map<String, Object?> toJson() => {
    'u': url,
    'r': resolvedUrl,
    't': title,
    'a': author,
    'th': thumbnail,
    's': siteName,
    'd': description,
    'e': embedUrl,
    'v': videoUrl,
    'at': fetchedAt?.millisecondsSinceEpoch,
  };

  static LinkInfo? fromJson(Object? j) {
    if (j is! Map || j['u'] is! String) return null;
    String? s(String k) =>
        j[k] is String && (j[k] as String).isNotEmpty ? j[k] as String : null;
    return LinkInfo(
      url: j['u'] as String,
      resolvedUrl: s('r'),
      title: s('t'),
      author: s('a'),
      thumbnail: s('th'),
      siteName: s('s'),
      description: s('d'),
      embedUrl: s('e'),
      videoUrl: s('v'),
      fetchedAt: j['at'] is int
          ? DateTime.fromMillisecondsSinceEpoch(j['at'] as int)
          : null,
    );
  }
}

/// A link ready to show: what it is, plus what was found out about it.
@immutable
class ResolvedLink {
  const ResolvedLink(this.link, this.info);
  final SocialLink link;
  final LinkInfo info;
}

/// Short-link hosts whose real address has to be followed first.
bool _isShort(SocialLink l) => l.needsResolve && l.handle == null;

String _unescape(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&#x27;', "'")
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&nbsp;', ' ')
    .replaceAllMapped(
      RegExp(r'&#(\d+);'),
      (m) => String.fromCharCode(int.parse(m.group(1)!)),
    )
    .replaceAllMapped(
      RegExp(r'&#x([0-9a-fA-F]+);'),
      (m) => String.fromCharCode(int.parse(m.group(1)!, radix: 16)),
    );

/// Reads Open Graph / Twitter card / <title> tags from a web page.
Map<String, String> parsePageMeta(String html) {
  final out = <String, String>{};
  final tag = RegExp(r'<meta\s[^>]*>', caseSensitive: false);
  final attr = RegExp(r'''([a-zA-Z:_-]+)\s*=\s*("([^"]*)"|'([^']*)')''');
  for (final m in tag.allMatches(html)) {
    final a = <String, String>{};
    for (final x in attr.allMatches(m.group(0)!)) {
      a[x.group(1)!.toLowerCase()] = x.group(3) ?? x.group(4) ?? '';
    }
    final key = (a['property'] ?? a['name'] ?? '').toLowerCase();
    final content = a['content'];
    if (key.isEmpty || content == null || content.trim().isEmpty) continue;
    out.putIfAbsent(key, () => _unescape(content.trim()));
  }
  final title = RegExp(
    r'<title[^>]*>([^<]*)</title>',
    caseSensitive: false,
  ).firstMatch(html)?.group(1);
  if (title != null && title.trim().isNotEmpty)
    out.putIfAbsent('title', () => _unescape(title.trim()));
  return out;
}

/// The plain text of an oEmbed `html` snippet's first paragraph (X posts).
String? oembedText(String? html) {
  if (html == null) return null;
  final p = RegExp(
    r'<p[^>]*>(.*?)</p>',
    dotAll: true,
  ).firstMatch(html)?.group(1);
  if (p == null) return null;
  final t = _unescape(
    p.replaceAll(RegExp(r'<br\s*/?>'), '\n').replaceAll(RegExp(r'<[^>]+>'), ''),
  ).trim();
  return t.isEmpty ? null : t;
}

/// The account DID inside a Bluesky oEmbed snippet.
String? blueskyDid(String? html) => html == null
    ? null
    : RegExp(
        r'at://(did:[a-z0-9]+:[A-Za-z0-9._:-]+)/',
      ).firstMatch(html)?.group(1);

/// Looks links up on the web and remembers what it found.
class SocialLinkService {
  SocialLinkService({http.Client? client, bool? allowNetwork})
    : _client = client ?? http.Client(),
      allowNetwork = allowNetwork ?? !_inTest;

  static bool get _inTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  final http.Client _client;

  /// Off in tests, so nothing reaches the internet.
  final bool allowNetwork;

  static const _prefsKey = 'social_link_cache_v1';
  static const _maxCached = 300;
  static const _maxAge = Duration(days: 14);
  static const _ua =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';

  final Map<String, LinkInfo> _memory = {};
  final Map<String, Future<ResolvedLink>> _inFlight = {};
  bool _loaded = false;

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_prefsKey);
      if (raw == null) return;
      final j = jsonDecode(raw);
      if (j is! List) return;
      for (final e in j) {
        final i = LinkInfo.fromJson(e);
        if (i != null) _memory[i.url] = i;
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final list = _memory.values.toList()
        ..sort(
          (a, b) => (b.fetchedAt ?? DateTime(2000)).compareTo(
            a.fetchedAt ?? DateTime(2000),
          ),
        );
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _prefsKey,
        jsonEncode([for (final i in list.take(_maxCached)) i.toJson()]),
      );
    } catch (_) {}
  }

  /// What [url] is and what it shows. Never throws: a link that can't be
  /// looked up still comes back, just without a title or picture.
  Future<ResolvedLink> resolve(String url) =>
      _inFlight.putIfAbsent(url, () => _resolveOnce(url));

  Future<ResolvedLink> _resolveOnce(String url) async {
    try {
      return await _resolve(url);
    } finally {
      unawaited(_inFlight.remove(url));
    }
  }

  Future<ResolvedLink> _resolve(String url) async {
    await _load();
    var link = SocialLink.parse(url);
    final cached = _memory[url];
    final fresh =
        cached != null &&
        cached.fetchedAt != null &&
        DateTime.now().difference(cached.fetchedAt!) < _maxAge;
    if (cached != null && (fresh || !allowNetwork))
      return ResolvedLink(_apply(link, cached), cached);
    if (!allowNetwork) return ResolvedLink(link, LinkInfo(url: url));

    String? resolved;
    if (_isShort(link)) {
      resolved = await _follow(url);
      if (resolved != null && resolved != url) link = link.resolvedTo(resolved);
    }
    final target = resolved ?? url;
    final info = await _lookUp(link, target);
    final full = LinkInfo(
      url: url,
      resolvedUrl: resolved,
      title: info.title,
      author: info.author,
      thumbnail: info.thumbnail,
      siteName: info.siteName,
      description: info.description,
      embedUrl: info.embedUrl,
      videoUrl: info.videoUrl,
      fetchedAt: DateTime.now(),
    );
    _memory[url] = full;
    unawaited(_save());
    return ResolvedLink(_apply(link, full), full);
  }

  /// Applies what was learned (a followed short link, a Bluesky embed).
  SocialLink _apply(SocialLink link, LinkInfo info) {
    var l = link;
    if (info.resolvedUrl != null && _isShort(l))
      l = l.resolvedTo(info.resolvedUrl!);
    if (!l.canEmbed && info.embedUrl != null) l = l.withEmbed(info.embedUrl!);
    return l;
  }

  /// Follows redirects by hand (up to 6) and returns the final address.
  Future<String?> _follow(String url) async {
    var current = Uri.tryParse(url);
    if (current == null) return null;
    for (var i = 0; i < 6; i++) {
      try {
        final req = http.Request('GET', current!)
          ..followRedirects = false
          ..headers['user-agent'] = _ua;
        final res = await _client.send(req).timeout(const Duration(seconds: 8));
        unawaited(res.stream.drain<void>().catchError((_) {}));
        final loc = res.headers['location'];
        if (res.statusCode >= 300 && res.statusCode < 400 && loc != null) {
          current = current.resolve(loc);
          continue;
        }
        return current.toString();
      } catch (_) {
        return i == 0 ? null : current.toString();
      }
    }
    return current.toString();
  }

  String? _oembedFor(SocialLink l, String url) {
    final u = Uri.encodeComponent(url);
    return switch (l.site.id) {
      'tiktok' => 'https://www.tiktok.com/oembed?url=$u',
      'youtube' => 'https://www.youtube.com/oembed?format=json&url=$u',
      'vimeo' => 'https://vimeo.com/api/oembed.json?url=$u',
      'soundcloud' => 'https://soundcloud.com/oembed?format=json&url=$u',
      'spotify' => 'https://open.spotify.com/oembed?url=$u',
      'reddit' => 'https://www.reddit.com/oembed?url=$u',
      'x' => 'https://publish.twitter.com/oembed?omit_script=1&dnt=true&url=$u',
      'dailymotion' => 'https://www.dailymotion.com/services/oembed?url=$u',
      'bluesky' => 'https://embed.bsky.app/oembed?url=$u',
      _ => null,
    };
  }

  Future<LinkInfo> _lookUp(SocialLink link, String url) async {
    final oembed = _oembedFor(link, url);
    if (oembed != null) {
      try {
        final res = await _client
            .get(Uri.parse(oembed), headers: {'user-agent': _ua})
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          final j = jsonDecode(utf8.decode(res.bodyBytes));
          if (j is Map) {
            String? s(String k) =>
                j[k] is String && (j[k] as String).trim().isNotEmpty
                ? (j[k] as String).trim()
                : null;
            final html = s('html');
            final did = link.site == SocialSite.bluesky
                ? blueskyDid(html)
                : null;
            final info = LinkInfo(
              url: url,
              title: s('title') ?? oembedText(html),
              author: s('author_name'),
              thumbnail: s('thumbnail_url'),
              siteName: s('provider_name'),
              description:
                  link.site == SocialSite.x || link.site == SocialSite.bluesky
                  ? oembedText(html)
                  : null,
              embedUrl: did != null && link.postId != null
                  ? 'https://embed.bsky.app/embed/$did/app.bsky.feed.post/${link.postId}'
                  : null,
            );
            if (!info.isEmpty) return info;
          }
        }
      } catch (_) {}
    }
    return _scrape(url);
  }

  Future<LinkInfo> _scrape(String url) async {
    try {
      final res = await _client
          .get(
            Uri.parse(url),
            headers: {'user-agent': _ua, 'accept': 'text/html'},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return LinkInfo(url: url);
      final type = res.headers['content-type'] ?? '';
      if (!type.contains('html')) return LinkInfo(url: url);
      final bytes = res.bodyBytes;
      final html = utf8.decode(
        bytes.length > 600000 ? bytes.sublist(0, 600000) : bytes,
        allowMalformed: true,
      );
      final m = parsePageMeta(html);
      String? abs(String? v) =>
          v == null ? null : Uri.parse(url).resolve(v).toString();
      final video =
          m['og:video:secure_url'] ?? m['og:video:url'] ?? m['og:video'];
      return LinkInfo(
        url: url,
        title: m['og:title'] ?? m['twitter:title'] ?? m['title'],
        author: m['author'] ?? m['article:author'] ?? m['twitter:creator'],
        thumbnail: abs(
          m['og:image'] ?? m['og:image:url'] ?? m['twitter:image'],
        ),
        siteName: m['og:site_name'],
        description:
            m['og:description'] ?? m['twitter:description'] ?? m['description'],
        videoUrl:
            video != null &&
                RegExp(
                  r'\.(mp4|m4v|mov|webm)(\?|$)',
                  caseSensitive: false,
                ).hasMatch(video)
            ? abs(video)
            : null,
      );
    } catch (_) {
      return LinkInfo(url: url);
    }
  }
}

final socialLinkServiceProvider = Provider<SocialLinkService>(
  (ref) => SocialLinkService(),
);

/// A shared link, looked up (cached for two weeks).
final resolvedLinkProvider = FutureProvider.family<ResolvedLink, String>(
  (ref, url) => ref.watch(socialLinkServiceProvider).resolve(url),
);
