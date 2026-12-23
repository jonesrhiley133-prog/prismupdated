/// Links to posts and videos from other apps (TikTok, Instagram, YouTube…),
/// and how to show each one inside Prism with the site's own official
/// embedded player, so it can be watched without leaving the app.
library;

/// How an embed is shaped on screen.
enum EmbedShape {
  /// Tall phone video (TikTok, Reels, Shorts).
  vertical,

  /// Wide video (YouTube, Vimeo, Twitch).
  landscape,

  /// A post with text and media (Instagram post, X, Reddit, Threads).
  post,

  /// A short audio player (Spotify track, SoundCloud).
  audio,
}

/// A site Prism knows how to embed.
class SocialSite {
  const SocialSite(this.id, this.name, this.color);
  final String id;
  final String name;

  /// Brand-ish colour used for the small site badge.
  final int color;

  static const tiktok = SocialSite('tiktok', 'TikTok', 0xFF000000);
  static const instagram = SocialSite('instagram', 'Instagram', 0xFFE1306C);
  static const youtube = SocialSite('youtube', 'YouTube', 0xFFFF0000);
  static const x = SocialSite('x', 'X', 0xFF000000);
  static const facebook = SocialSite('facebook', 'Facebook', 0xFF1877F2);
  static const reddit = SocialSite('reddit', 'Reddit', 0xFFFF4500);
  static const threads = SocialSite('threads', 'Threads', 0xFF000000);
  static const bluesky = SocialSite('bluesky', 'Bluesky', 0xFF0085FF);
  static const tumblr = SocialSite('tumblr', 'Tumblr', 0xFF36465D);
  static const pinterest = SocialSite('pinterest', 'Pinterest', 0xFFE60023);
  static const vimeo = SocialSite('vimeo', 'Vimeo', 0xFF1AB7EA);
  static const twitch = SocialSite('twitch', 'Twitch', 0xFF9146FF);
  static const spotify = SocialSite('spotify', 'Spotify', 0xFF1DB954);
  static const soundcloud = SocialSite('soundcloud', 'SoundCloud', 0xFFFF5500);
  static const dailymotion = SocialSite(
    'dailymotion',
    'Dailymotion',
    0xFF0066DC,
  );
  static const streamable = SocialSite('streamable', 'Streamable', 0xFF0F90FA);
  static const snapchat = SocialSite('snapchat', 'Snapchat', 0xFFFFFC00);
  static const linkedin = SocialSite('linkedin', 'LinkedIn', 0xFF0A66C2);
  static const web = SocialSite('web', 'Link', 0xFF607D8B);

  static const all = [
    tiktok,
    instagram,
    youtube,
    x,
    facebook,
    reddit,
    threads,
    bluesky,
    tumblr,
    pinterest, //
    vimeo,
    twitch,
    spotify,
    soundcloud,
    dailymotion,
    streamable,
    snapchat,
    linkedin,
    web,
  ];

  static SocialSite byId(String? id) =>
      all.firstWhere((s) => s.id == id, orElse: () => web);
}

/// The address embedded pages are loaded from. Some players (YouTube,
/// Twitch) need to know the embedding site.
const socialEmbedOrigin = 'https://com.prismplural.prism';
const socialEmbedParent = 'com.prismplural.prism';

final _urlRe = RegExp(r'''https?://[^\s<>"'`\]\[)(]+''', caseSensitive: false);

/// Every web link in [text], in order, without duplicates. Trailing
/// punctuation from the sentence around it is dropped.
List<String> findLinks(String text) {
  final out = <String>[];
  for (final m in _urlRe.allMatches(text)) {
    var u = m.group(0)!;
    while (u.isNotEmpty && '.,!?;:*_~'.contains(u[u.length - 1])) {
      u = u.substring(0, u.length - 1);
    }
    final parsed = Uri.tryParse(u);
    if (parsed == null || parsed.host.isEmpty || !parsed.host.contains('.'))
      continue;
    if (!out.contains(u)) out.add(u);
  }
  return out;
}

/// The first web link in [text], or null.
String? firstLink(String text) => findLinks(text).firstOrNull;

String _host(Uri u) {
  var h = u.host.toLowerCase();
  for (final p in const [
    'www.',
    'm.',
    'mobile.',
    'vm.',
    'vt.',
    'old.',
    'new.',
    'music.',
  ]) {
    if (h.startsWith(p) && h.split('.').length > 2) h = h.substring(p.length);
  }
  return h;
}

bool _is(String host, String domain) =>
    host == domain || host.endsWith('.$domain');

final _ytId = RegExp(r'^[A-Za-z0-9_-]{11}$');

/// A recognised link to something that can be shown inside Prism.
class SocialLink {
  const SocialLink._({
    required this.url,
    required this.site,
    this.embedUrl,
    this.shape = EmbedShape.post,
    this.needsResolve = false,
    this.directVideo = false,
    this.directImage = false,
    this.height,
    this.handle,
    this.postId,
  });

  /// The link as shared.
  final String url;
  final SocialSite site;

  /// The site's official embed page, or null when there isn't one (the
  /// page itself is shown inside Prism instead).
  final String? embedUrl;
  final EmbedShape shape;

  /// A short link (vm.tiktok.com, pin.it, …) that has to be followed to
  /// the real address before it can be embedded.
  final bool needsResolve;

  /// The link points straight at a video or picture file.
  final bool directVideo;
  final bool directImage;

  /// Preferred player height for posts and audio, in logical pixels.
  final double? height;

  /// Bluesky: the account handle and post key, for resolving the embed.
  final String? handle;
  final String? postId;

  bool get canEmbed => embedUrl != null || directVideo || directImage;

  /// Width / height for the player area.
  double get aspect => switch (shape) {
    EmbedShape.vertical => 9 / 16,
    EmbedShape.landscape => 16 / 9,
    EmbedShape.post || EmbedShape.audio => 1,
  };

  /// Reads [url]. Never null: unknown sites come back as plain web links.
  static SocialLink parse(String url) {
    final u = Uri.tryParse(url.trim());
    if (u == null || u.host.isEmpty)
      return SocialLink._(url: url, site: SocialSite.web);
    final h = _host(u);
    final full = u.host.toLowerCase();
    final seg = u.pathSegments.where((s) => s.isNotEmpty).toList();
    String? at(int i) => i < seg.length ? seg[i] : null;
    SocialLink link(
      SocialSite site,
      String? embed,
      EmbedShape shape, {
      double? height,
      bool resolve = false,
    }) => SocialLink._(
      url: url,
      site: site,
      embedUrl: embed,
      shape: shape,
      height: height,
      needsResolve: resolve,
    );
    SocialLink short(SocialSite site, EmbedShape shape) =>
        link(site, null, shape, resolve: true);

    final path = u.path.toLowerCase();
    if (RegExp(r'\.(mp4|m4v|mov|webm)$').hasMatch(path)) {
      return SocialLink._(
        url: url,
        site: SocialSite.web,
        shape: EmbedShape.landscape,
        directVideo: true,
      );
    }
    if (RegExp(r'\.(jpe?g|png|gif|webp)$').hasMatch(path)) {
      return SocialLink._(url: url, site: SocialSite.web, directImage: true);
    }

    // ---- TikTok
    if (_is(h, 'tiktok.com')) {
      if (full.startsWith('vm.') || full.startsWith('vt.') || at(0) == 't')
        return short(SocialSite.tiktok, EmbedShape.vertical);
      final i = seg.indexWhere((s) => s == 'video' || s == 'photo' || s == 'v');
      final raw = i >= 0 ? at(i + 1) : null;
      final id = raw?.replaceAll('.html', '');
      if (id != null && RegExp(r'^\d{6,}$').hasMatch(id)) {
        final photo = seg[i] == 'photo';
        return link(
          SocialSite.tiktok,
          photo
              ? 'https://www.tiktok.com/embed/v2/$id'
              : 'https://www.tiktok.com/player/v1/$id?music_info=1&description=1&rel=0',
          EmbedShape.vertical,
        );
      }
      return link(SocialSite.tiktok, null, EmbedShape.vertical);
    }

    // ---- Instagram
    if (_is(h, 'instagram.com') || h == 'instagr.am') {
      final kind = at(0);
      final code = at(1);
      if (code != null && const ['p', 'reel', 'reels', 'tv'].contains(kind)) {
        final path = kind == 'p' ? 'p' : 'reel';
        return link(
          SocialSite.instagram,
          'https://www.instagram.com/$path/$code/embed/captioned/',
          kind == 'p' ? EmbedShape.post : EmbedShape.vertical,
          height: kind == 'p' ? 620 : null,
        );
      }
      if (h == 'instagr.am')
        return short(SocialSite.instagram, EmbedShape.post);
      return link(SocialSite.instagram, null, EmbedShape.post);
    }

    // ---- YouTube
    if (_is(h, 'youtube.com') ||
        h == 'youtu.be' ||
        _is(h, 'youtube-nocookie.com')) {
      String? id;
      var vertical = false;
      if (h == 'youtu.be') {
        id = at(0);
      } else {
        id = u.queryParameters['v'];
        if (id == null &&
            seg.length >= 2 &&
            const ['embed', 'shorts', 'live', 'v'].contains(seg[0])) {
          id = seg[1];
          vertical = seg[0] == 'shorts';
        }
      }
      if (id != null && _ytId.hasMatch(id)) {
        final start = u.queryParameters['t']?.replaceAll(RegExp(r'[^0-9]'), '');
        return link(
          SocialSite.youtube,
          'https://www.youtube.com/embed/$id?playsinline=1&rel=0&modestbranding=1${start == null || start.isEmpty ? '' : '&start=$start'}',
          vertical ? EmbedShape.vertical : EmbedShape.landscape,
        );
      }
      return link(SocialSite.youtube, null, EmbedShape.landscape);
    }

    // ---- X / Twitter
    if (_is(h, 'x.com') ||
        _is(h, 'twitter.com') ||
        h == 'fxtwitter.com' ||
        h == 'vxtwitter.com') {
      final i = seg.indexOf('status');
      final id = i >= 0 ? at(i + 1) : null;
      if (id != null && RegExp(r'^\d+$').hasMatch(id)) {
        return link(
          SocialSite.x,
          'https://platform.twitter.com/embed/Tweet.html?id=$id&dnt=true',
          EmbedShape.post,
          height: 560,
        );
      }
      return link(SocialSite.x, null, EmbedShape.post);
    }
    if (h == 't.co') return short(SocialSite.x, EmbedShape.post);

    // ---- Facebook
    if (_is(h, 'facebook.com') || h == 'fb.watch' || h == 'fb.com') {
      if (h == 'fb.watch' || at(0) == 'share')
        return short(SocialSite.facebook, EmbedShape.landscape);
      final enc = Uri.encodeComponent(url);
      final reel = at(0) == 'reel';
      final video = reel || seg.contains('videos') || at(0) == 'watch';
      if (video) {
        return link(
          SocialSite.facebook,
          'https://www.facebook.com/plugins/video.php?href=$enc&show_text=false',
          reel ? EmbedShape.vertical : EmbedShape.landscape,
        );
      }
      return link(
        SocialSite.facebook,
        'https://www.facebook.com/plugins/post.php?href=$enc&show_text=true',
        EmbedShape.post,
        height: 560,
      );
    }

    // ---- Reddit
    if (_is(h, 'reddit.com') || h == 'redd.it') {
      if (h == 'redd.it' || (seg.length >= 3 && seg[0] == 'r' && seg[2] == 's'))
        return short(SocialSite.reddit, EmbedShape.post);
      final i = seg.indexOf('comments');
      if (i >= 0 && at(i + 1) != null) {
        final p = seg.take(i + 3).join('/');
        return link(
          SocialSite.reddit,
          'https://embed.reddit.com/$p/?embed=true&showmedia=true',
          EmbedShape.post,
          height: 520,
        );
      }
      return link(SocialSite.reddit, null, EmbedShape.post);
    }

    // ---- Threads
    if (_is(h, 'threads.net') || _is(h, 'threads.com')) {
      final i = seg.indexOf('post');
      if (i >= 1 && at(i + 1) != null) {
        return link(
          SocialSite.threads,
          'https://www.threads.net/${seg[i - 1]}/post/${seg[i + 1]}/embed',
          EmbedShape.post,
          height: 560,
        );
      }
      return link(SocialSite.threads, null, EmbedShape.post);
    }

    // ---- Bluesky (the embed needs the account's DID, looked up later)
    if (_is(h, 'bsky.app')) {
      if (seg.length >= 4 && seg[0] == 'profile' && seg[2] == 'post') {
        final handle = seg[1];
        final rkey = seg[3];
        return SocialLink._(
          url: url,
          site: SocialSite.bluesky,
          embedUrl: handle.startsWith('did:')
              ? 'https://embed.bsky.app/embed/$handle/app.bsky.feed.post/$rkey'
              : null,
          shape: EmbedShape.post,
          height: 460,
          handle: handle,
          postId: rkey,
          needsResolve: !handle.startsWith('did:'),
        );
      }
      return link(SocialSite.bluesky, null, EmbedShape.post);
    }

    // ---- Pinterest
    if (h.contains('pinterest.') || h == 'pin.it') {
      if (h == 'pin.it') return short(SocialSite.pinterest, EmbedShape.post);
      final i = seg.indexOf('pin');
      final id = i >= 0 ? at(i + 1)?.split('-').last : null;
      if (id != null && RegExp(r'^\d+$').hasMatch(id)) {
        return link(
          SocialSite.pinterest,
          'https://assets.pinterest.com/ext/embed.html?id=$id',
          EmbedShape.post,
          height: 600,
        );
      }
      return link(SocialSite.pinterest, null, EmbedShape.post);
    }

    // ---- Vimeo
    if (_is(h, 'vimeo.com')) {
      final id = seg.lastWhere(
        (s) => RegExp(r'^\d+$').hasMatch(s),
        orElse: () => '',
      );
      return link(
        SocialSite.vimeo,
        id.isEmpty ? null : 'https://player.vimeo.com/video/$id?playsinline=1',
        EmbedShape.landscape,
      );
    }

    // ---- Twitch
    if (_is(h, 'twitch.tv')) {
      const p = 'parent=$socialEmbedParent';
      if (h == 'clips.twitch.tv' && at(0) != null) {
        return link(
          SocialSite.twitch,
          'https://clips.twitch.tv/embed?clip=${at(0)}&$p&autoplay=true',
          EmbedShape.landscape,
        );
      }
      final clip = seg.indexOf('clip');
      if (clip >= 0 && at(clip + 1) != null) {
        return link(
          SocialSite.twitch,
          'https://clips.twitch.tv/embed?clip=${at(clip + 1)}&$p&autoplay=true',
          EmbedShape.landscape,
        );
      }
      if (at(0) == 'videos' && at(1) != null) {
        return link(
          SocialSite.twitch,
          'https://player.twitch.tv/?video=${at(1)}&$p&autoplay=true',
          EmbedShape.landscape,
        );
      }
      if (at(0) != null && seg.length == 1) {
        return link(
          SocialSite.twitch,
          'https://player.twitch.tv/?channel=${at(0)}&$p&autoplay=true',
          EmbedShape.landscape,
        );
      }
      return link(SocialSite.twitch, null, EmbedShape.landscape);
    }

    // ---- Spotify
    if (h == 'open.spotify.com' || h == 'spotify.com') {
      final s = seg.where((x) => !x.startsWith('intl-')).toList();
      if (s.length >= 2 &&
          const [
            'track',
            'album',
            'playlist',
            'episode',
            'show',
            'artist',
          ].contains(s[0])) {
        return link(
          SocialSite.spotify,
          'https://open.spotify.com/embed/${s[0]}/${s[1]}',
          EmbedShape.audio,
          height: s[0] == 'track' || s[0] == 'episode' ? 152 : 380,
        );
      }
      return link(SocialSite.spotify, null, EmbedShape.audio);
    }
    if (h == 'spotify.link') return short(SocialSite.spotify, EmbedShape.audio);

    // ---- SoundCloud
    if (_is(h, 'soundcloud.com')) {
      if (full.startsWith('on.'))
        return short(SocialSite.soundcloud, EmbedShape.audio);
      if (seg.length >= 2) {
        return link(
          SocialSite.soundcloud,
          'https://w.soundcloud.com/player/?url=${Uri.encodeComponent(url)}&visual=true&show_comments=false',
          EmbedShape.audio,
          height: 300,
        );
      }
      return link(SocialSite.soundcloud, null, EmbedShape.audio);
    }

    // ---- Dailymotion
    if (_is(h, 'dailymotion.com') || h == 'dai.ly') {
      final id = h == 'dai.ly'
          ? at(0)
          : (seg.contains('video') ? at(seg.indexOf('video') + 1) : null);
      return link(
        SocialSite.dailymotion,
        id == null ? null : 'https://www.dailymotion.com/embed/video/$id',
        EmbedShape.landscape,
      );
    }

    // ---- Streamable
    if (_is(h, 'streamable.com')) {
      final id = at(0) == 'e' ? at(1) : at(0);
      return link(
        SocialSite.streamable,
        id == null ? null : 'https://streamable.com/e/$id',
        EmbedShape.landscape,
      );
    }

    // ---- Sites with no public embed: shown as a preview, opened inside Prism.
    if (_is(h, 'tumblr.com'))
      return link(SocialSite.tumblr, null, EmbedShape.post);
    if (_is(h, 'snapchat.com'))
      return link(SocialSite.snapchat, null, EmbedShape.vertical);
    if (_is(h, 'linkedin.com'))
      return link(SocialSite.linkedin, null, EmbedShape.post);

    return SocialLink._(url: url, site: SocialSite.web);
  }

  /// A copy pointing at [resolvedUrl] (after following a short link).
  SocialLink resolvedTo(String resolvedUrl) {
    final r = parse(resolvedUrl);
    return SocialLink._(
      url: url,
      site: r.site == SocialSite.web ? site : r.site,
      embedUrl: r.embedUrl,
      shape: r.site == SocialSite.web ? shape : r.shape,
      directVideo: r.directVideo,
      directImage: r.directImage,
      height: r.height,
      handle: r.handle,
      postId: r.postId,
      needsResolve: r.needsResolve && r.handle != null,
    );
  }

  /// A copy with an embed found later (Bluesky).
  SocialLink withEmbed(String embed) => SocialLink._(
    url: url,
    site: site,
    embedUrl: embed,
    shape: shape,
    height: height,
    handle: handle,
    postId: postId,
  );

  /// The link without tracking junk, for showing to people.
  String get display {
    final u = Uri.tryParse(url);
    if (u == null) return url;
    final p = u.path == '/' ? '' : u.path;
    final s = '${u.host.replaceFirst('www.', '')}$p';
    return s.length > 60 ? '${s.substring(0, 57)}…' : s;
  }
}

/// Recognised links in [text] that Prism can show as a card (everything
/// but plain links to Prism-internal schemes).
List<SocialLink> socialLinksIn(String text, {int max = 4}) => [
  for (final u in findLinks(text).take(max)) SocialLink.parse(u),
];

/// The embed page loaded in Prism's player: the site's official embed in a
/// full-size frame.
String socialEmbedHtml(String embedUrl, {bool dark = true}) {
  final src = embedUrl.replaceAll('&', '&amp;').replaceAll('"', '&quot;');
  final bg = dark ? '#000' : '#fff';
  return '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%;background:$bg;overflow:hidden}iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style></head>
<body><iframe src="$src" allow="autoplay; encrypted-media; picture-in-picture; fullscreen; clipboard-write" allowfullscreen scrolling="yes"></iframe></body></html>''';
}
