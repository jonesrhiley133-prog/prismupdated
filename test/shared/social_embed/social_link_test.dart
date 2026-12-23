import 'package:flutter_test/flutter_test.dart';
import 'package:prism_plurality/shared/social_embed/social_link.dart';

void main() {
  group('findLinks', () {
    test('pulls links out of shared text and drops sentence punctuation', () {
      const shared = 'Check out this video! https://vm.tiktok.com/ZMabc123/. Also (https://youtu.be/dQw4w9WgXcQ?si=x), ok?';
      expect(findLinks(shared), ['https://vm.tiktok.com/ZMabc123/', 'https://youtu.be/dQw4w9WgXcQ?si=x']);
    });

    test('ignores duplicates and things that are not web links', () {
      expect(findLinks('a https://x.com/a/status/1 b https://x.com/a/status/1 prism-media://abc http://localhost'), [
        'https://x.com/a/status/1',
      ]);
      expect(firstLink('no links here'), isNull);
    });
  });

  group('SocialLink.parse', () {
    test('TikTok videos use the official player; short links need resolving', () {
      final v = SocialLink.parse('https://www.tiktok.com/@someone/video/7312345678901234567?is_from_webapp=1');
      expect(v.site, SocialSite.tiktok);
      expect(v.shape, EmbedShape.vertical);
      expect(v.embedUrl, startsWith('https://www.tiktok.com/player/v1/7312345678901234567'));
      final s = SocialLink.parse('https://vm.tiktok.com/ZMabc123/');
      expect(s.needsResolve, isTrue);
      expect(s.canEmbed, isFalse);
      final r = s.resolvedTo('https://www.tiktok.com/@someone/video/7312345678901234567');
      expect(r.canEmbed, isTrue);
      expect(r.url, 'https://vm.tiktok.com/ZMabc123/');
    });

    test('Instagram posts and reels', () {
      final reel = SocialLink.parse('https://www.instagram.com/reel/C1a2b3c4d5/?igsh=abc');
      expect(reel.site, SocialSite.instagram);
      expect(reel.shape, EmbedShape.vertical);
      expect(reel.embedUrl, 'https://www.instagram.com/reel/C1a2b3c4d5/embed/captioned/');
      final post = SocialLink.parse('https://instagram.com/p/XYZ123/');
      expect(post.shape, EmbedShape.post);
      expect(post.embedUrl, 'https://www.instagram.com/p/XYZ123/embed/captioned/');
    });

    test('YouTube watch, short links, Shorts and start times', () {
      expect(SocialLink.parse('https://www.youtube.com/watch?v=dQw4w9WgXcQ').embedUrl, contains('/embed/dQw4w9WgXcQ'));
      expect(SocialLink.parse('https://youtu.be/dQw4w9WgXcQ?t=42').embedUrl, contains('start=42'));
      final shorts = SocialLink.parse('https://youtube.com/shorts/dQw4w9WgXcQ?feature=share');
      expect(shorts.shape, EmbedShape.vertical);
      expect(SocialLink.parse('https://m.youtube.com/watch?v=dQw4w9WgXcQ').site, SocialSite.youtube);
    });

    test('X, Reddit, Threads, Facebook, Pinterest', () {
      expect(SocialLink.parse('https://x.com/someone/status/1790000000000000000?s=46').embedUrl, contains('Tweet.html?id=1790000000000000000'));
      expect(SocialLink.parse('https://twitter.com/someone/status/123').site, SocialSite.x);
      expect(
        SocialLink.parse('https://www.reddit.com/r/aww/comments/abc123/cute_dog/').embedUrl,
        startsWith('https://embed.reddit.com/r/aww/comments/abc123/cute_dog/'),
      );
      expect(SocialLink.parse('https://www.reddit.com/r/aww/s/Xyz').needsResolve, isTrue);
      expect(SocialLink.parse('https://www.threads.net/@someone/post/C9xyz').embedUrl, 'https://www.threads.net/@someone/post/C9xyz/embed');
      final fbReel = SocialLink.parse('https://www.facebook.com/reel/123456789');
      expect(fbReel.shape, EmbedShape.vertical);
      expect(fbReel.embedUrl, contains('plugins/video.php'));
      expect(SocialLink.parse('https://fb.watch/abc/').needsResolve, isTrue);
      expect(SocialLink.parse('https://www.pinterest.com/pin/123456789012/').embedUrl, contains('embed.html?id=123456789012'));
    });

    test('Bluesky waits for the account id unless the link has it', () {
      final b = SocialLink.parse('https://bsky.app/profile/someone.bsky.social/post/3kabc');
      expect(b.site, SocialSite.bluesky);
      expect(b.needsResolve, isTrue);
      expect(b.handle, 'someone.bsky.social');
      expect(b.withEmbed('https://embed.bsky.app/x').canEmbed, isTrue);
      expect(SocialLink.parse('https://bsky.app/profile/did:plc:abc/post/3kabc').embedUrl, 'https://embed.bsky.app/embed/did:plc:abc/app.bsky.feed.post/3kabc');
    });

    test('video and audio services', () {
      expect(SocialLink.parse('https://vimeo.com/76979871').embedUrl, startsWith('https://player.vimeo.com/video/76979871'));
      expect(SocialLink.parse('https://clips.twitch.tv/FunnyClip').embedUrl, contains('parent=$socialEmbedParent'));
      final sp = SocialLink.parse('https://open.spotify.com/intl-es/track/4uLU6hMCjMI75M1A2tKUQC?si=1');
      expect(sp.embedUrl, 'https://open.spotify.com/embed/track/4uLU6hMCjMI75M1A2tKUQC');
      expect(sp.height, 152);
      expect(SocialLink.parse('https://soundcloud.com/artist/song').shape, EmbedShape.audio);
      expect(SocialLink.parse('https://www.dailymotion.com/video/x8abc').embedUrl, 'https://www.dailymotion.com/embed/video/x8abc');
      expect(SocialLink.parse('https://streamable.com/abc12').embedUrl, 'https://streamable.com/e/abc12');
    });

    test('files and unknown sites', () {
      expect(SocialLink.parse('https://cdn.example.com/clip.mp4').directVideo, isTrue);
      expect(SocialLink.parse('https://cdn.example.com/pic.PNG').directImage, isTrue);
      final web = SocialLink.parse('https://example.com/article');
      expect(web.site, SocialSite.web);
      expect(web.canEmbed, isFalse);
      expect(SocialLink.parse('https://www.tumblr.com/someone/123').site, SocialSite.tumblr);
    });

    test('display text is short and readable', () {
      expect(SocialLink.parse('https://www.example.com/a/b?utm=1').display, 'example.com/a/b');
    });
  });

  test('embed page escapes the address', () {
    final html = socialEmbedHtml('https://e.com/x?a=1&b="2"');
    expect(html, contains('a=1&amp;b=&quot;2&quot;'));
  });
}
