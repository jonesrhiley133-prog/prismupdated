import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

import 'package:prism_plurality/features/discord/discord_screen.dart' show DiscordInviteCard;
import 'package:prism_plurality/features/discord/discord_servers.dart' show discordInviteCode;
import 'package:prism_plurality/shared/social_embed/social_link.dart';
import 'package:prism_plurality/shared/social_embed/social_link_service.dart';
import 'package:prism_plurality/shared/ui_kit.dart';
import 'package:prism_plurality/shared/widgets/prism_spinner.dart';

/// Embedded players need a real web view (phones, tablets and Macs).
bool get socialEmbedSupported =>
    !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS);

/// Opens [url] outside Prism (the site's app or the browser). This is the
/// only thing that leaves Prism: everything else plays in place.
Future<void> openLinkOutside(BuildContext context, String url) async {
  final u = Uri.tryParse(url);
  if (u == null) return;
  final ok = await launchUrl(
    u,
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!ok && context.mounted) {
    PrismToast.error(
      context,
      message: tr(
        context,
        'Couldn’t open that link.',
        'No se pudo abrir ese enlace.',
      ),
    );
  }
}

IconData socialSiteIcon(SocialSite s) => switch (s.id) {
  'tiktok' => PhosphorIcons.tiktokLogo(PhosphorIconsStyle.fill),
  'instagram' => PhosphorIcons.instagramLogo(PhosphorIconsStyle.fill),
  'youtube' => PhosphorIcons.youtubeLogo(PhosphorIconsStyle.fill),
  'x' => PhosphorIcons.xLogo(PhosphorIconsStyle.fill),
  'facebook' => PhosphorIcons.facebookLogo(PhosphorIconsStyle.fill),
  'reddit' => PhosphorIcons.redditLogo(PhosphorIconsStyle.fill),
  'threads' => PhosphorIcons.threadsLogo(PhosphorIconsStyle.fill),
  'bluesky' => PhosphorIcons.butterfly(PhosphorIconsStyle.fill),
  'tumblr' => PhosphorIcons.tumblrLogo(PhosphorIconsStyle.fill),
  'pinterest' => PhosphorIcons.pinterestLogo(PhosphorIconsStyle.fill),
  'twitch' => PhosphorIcons.twitchLogo(PhosphorIconsStyle.fill),
  'spotify' => PhosphorIcons.spotifyLogo(PhosphorIconsStyle.fill),
  'soundcloud' => PhosphorIcons.soundcloudLogo(PhosphorIconsStyle.fill),
  'snapchat' => PhosphorIcons.snapchatLogo(PhosphorIconsStyle.fill),
  'linkedin' => PhosphorIcons.linkedinLogo(PhosphorIconsStyle.fill),
  'vimeo' ||
  'dailymotion' ||
  'streamable' => PhosphorIcons.filmStrip(PhosphorIconsStyle.fill),
  _ => PhosphorIcons.globe(),
};

/// Cards for the links in [text] (posts, videos, songs…), each playable in
/// place. Shows nothing when [text] has no links.
class SocialEmbeds extends StatelessWidget {
  const SocialEmbeds({
    super.key,
    required this.text,
    this.max = 3,
    this.padding = const EdgeInsets.only(top: 10),
  });

  final String text;
  final int max;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final links = findLinks(text).take(max).toList();
    if (links.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, u) in links.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            SocialEmbedCard(url: u),
          ],
        ],
      ),
    );
  }
}

/// One shared link: the site, who posted it and a preview, which plays
/// right here when tapped. The link underneath is the only thing that
/// opens it outside Prism.
class SocialEmbedCard extends ConsumerStatefulWidget {
  const SocialEmbedCard({
    super.key,
    required this.url,
    this.onPlayingChanged,
    this.maxPlayerHeight = 560,
    this.onDark = false,
  });

  final String url;

  /// Told when the player starts or stops (stories pause their timer).
  final ValueChanged<bool>? onPlayingChanged;
  final double maxPlayerHeight;

  /// Drawn over a dark picture (stories): uses light text.
  final bool onDark;

  @override
  ConsumerState<SocialEmbedCard> createState() => _SocialEmbedCardState();
}

class _SocialEmbedCardState extends ConsumerState<SocialEmbedCard> {
  bool _playing = false;

  void _setPlaying(bool v) {
    if (_playing == v) return;
    setState(() => _playing = v);
    widget.onPlayingChanged?.call(v);
  }

  @override
  Widget build(BuildContext context) {
    // Discord invites: the server and a Join button instead of a page.
    final invite = discordInviteCode(widget.url);
    if (invite != null) return DiscordInviteCard(code: invite, onDark: widget.onDark);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final resolved = ref.watch(resolvedLinkProvider(widget.url)).value;
    final link = resolved?.link ?? SocialLink.parse(widget.url);
    final info = resolved?.info ?? LinkInfo(url: widget.url);
    final playable =
        socialEmbedSupported && (link.canEmbed || info.videoUrl != null);
    final site = link.site == SocialSite.web && info.siteName != null
        ? info.siteName!
        : link.site.name;
    final title = info.title ?? info.description;
    final fg = widget.onDark ? Colors.white : cs.onSurface;
    final muted = widget.onDark ? Colors.white70 : cs.onSurfaceVariant;
    final simple =
        !link.canEmbed && !link.needsResolve && info.videoUrl == null;

    Future<void> openInside() async {
      _setPlaying(false);
      await showSocialViewer(context, widget.url);
    }

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 6),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: Color(link.site.color),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              socialSiteIcon(link.site),
              size: 15,
              color:
                  ThemeData.estimateBrightnessForColor(
                        Color(link.site.color),
                      ) ==
                      Brightness.dark
                  ? Colors.white
                  : Colors.black,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: site,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (info.author != null)
                    TextSpan(
                      text: ' · ${info.author}',
                      style: TextStyle(color: muted),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge?.copyWith(color: fg),
            ),
          ),
          if (_playing)
            PrismIconButton(
              icon: PhosphorIcons.stop(),
              size: 34,
              iconSize: 16,
              color: muted,
              tooltip: tr(context, 'Stop', 'Detener'),
              onPressed: () => _setPlaying(false),
            ),
          if (socialEmbedSupported)
            PrismIconButton(
              icon: PhosphorIcons.cornersOut(),
              size: 34,
              iconSize: 16,
              color: muted,
              tooltip: tr(
                context,
                'View full screen',
                'Ver en pantalla completa',
              ),
              onPressed: openInside,
            ),
        ],
      ),
    );

    Widget media() {
      if (_playing && playable) {
        return LayoutBuilder(
          builder: (context, box) {
            final size = playerSize(link, box.maxWidth, widget.maxPlayerHeight);
            return Center(
              child: SizedBox(
                width: size.width,
                height: size.height,
                child: SocialPlayer(link: link, info: info),
              ),
            );
          },
        );
      }
      return _Preview(
        link: link,
        info: info,
        compact: simple,
        maxHeight: widget.maxPlayerHeight,
        onTap: playable ? () => _setPlaying(true) : openInside,
        playLabel: simple
            ? tr(context, 'Open here', 'Abrir aquí')
            : link.shape == EmbedShape.post
            ? tr(context, 'View post', 'Ver publicación')
            : link.shape == EmbedShape.audio
            ? tr(context, 'Listen', 'Escuchar')
            : tr(context, 'Play', 'Reproducir'),
      );
    }

    final linkRow = Semantics(
      link: true,
      label: tr(
        context,
        'Open link outside Prism: ${link.display}',
        'Abrir enlace fuera de Prism: ${link.display}',
      ),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => openLinkOutside(context, widget.url),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          child: Row(
            children: [
              Icon(PhosphorIcons.link(), size: 15, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  link.display,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: widget.onDark ? Colors.white : cs.primary,
                    decoration: TextDecoration.underline,
                    decorationColor: (widget.onDark ? Colors.white : cs.primary)
                        .withValues(alpha: 0.5),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(PhosphorIcons.arrowSquareOut(), size: 14, color: muted),
            ],
          ),
        ),
      ),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.onDark
            ? Colors.black.withValues(alpha: 0.55)
            : lookFill(theme, cs.surfaceContainerHigh.withValues(alpha: 0.9)),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (widget.onDark ? Colors.white : cs.outlineVariant).withValues(
            alpha: 0.35,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          header,
          media(),
          if (title != null && !simple)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(color: fg),
              ),
            ),
          linkRow,
        ],
      ),
    );
  }
}

/// The size of the player for [link] in [width], kept under [maxHeight].
Size playerSize(SocialLink link, double width, double maxHeight) {
  switch (link.shape) {
    case EmbedShape.vertical:
      final h = math.min(width * 16 / 9, maxHeight);
      return Size(math.min(width, h * 9 / 16), h);
    case EmbedShape.landscape:
      return Size(width, math.min(width * 9 / 16, maxHeight));
    case EmbedShape.post:
      return Size(width, math.min(link.height ?? 520, maxHeight));
    case EmbedShape.audio:
      return Size(width, math.min(link.height ?? 160, maxHeight));
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.link,
    required this.info,
    required this.onTap,
    required this.playLabel,
    this.compact = false,
    this.maxHeight = 560,
  });

  final SocialLink link;
  final LinkInfo info;
  final VoidCallback onTap;
  final String playLabel;
  final bool compact;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final brand = Color(link.site.color);
    final thumb = link.directImage ? link.url : info.thumbnail;
    Widget picture({BoxFit fit = BoxFit.cover}) => thumb == null
        ? DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  brand.withValues(alpha: 0.85),
                  Color.lerp(brand, cs.primary, 0.6)!.withValues(alpha: 0.7),
                ],
              ),
            ),
            child: Align(
              alignment: const Alignment(0, -0.45),
              child: Icon(
                socialSiteIcon(link.site),
                size: 44,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          )
        : Image.network(
            thumb,
            fit: fit,
            errorBuilder: (_, _, _) => ColoredBox(
              color: brand.withValues(alpha: 0.6),
              child: Center(
                child: Icon(
                  socialSiteIcon(link.site),
                  size: 40,
                  color: Colors.white,
                ),
              ),
            ),
          );

    if (compact) {
      return Semantics(
        button: true,
        label: '$playLabel: ${info.title ?? link.display}',
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(width: 72, height: 72, child: picture()),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        info.title ?? link.display,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (info.description != null &&
                          info.description != info.title)
                        Text(
                          info.description!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final double aspect = switch (link.shape) {
      EmbedShape.vertical => 4 / 5,
      EmbedShape.landscape => 16 / 9,
      EmbedShape.post => 4 / 3,
      EmbedShape.audio => 3.0,
    };
    final child = Stack(
      fit: StackFit.expand,
      children: [
        picture(),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0x66000000)],
            ),
          ),
        ),
        Align(
          alignment: thumb == null
              ? const Alignment(0, 0.35)
              : Alignment.center,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  link.shape == EmbedShape.post
                      ? PhosphorIcons.eye(PhosphorIconsStyle.fill)
                      : PhosphorIcons.play(PhosphorIconsStyle.fill),
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  playLabel,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    return Semantics(
      button: true,
      label: '$playLabel: ${info.title ?? link.site.name}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = math.min(box.maxWidth, maxHeight * aspect);
            return Center(
              child: SizedBox(width: w, height: w / aspect, child: child),
            );
          },
        ),
      ),
    );
  }
}

/// Plays [link] in place with the site's own embedded player (or the video
/// file itself). Links inside the player never take people out of Prism on
/// their own: they're offered as a button instead.
class SocialPlayer extends StatefulWidget {
  const SocialPlayer({
    super.key,
    required this.link,
    required this.info,
    this.page = false,
  });

  final SocialLink link;
  final LinkInfo info;

  /// Show the web page itself (for sites without an embedded player).
  final bool page;

  @override
  State<SocialPlayer> createState() => _SocialPlayerState();
}

class _SocialPlayerState extends State<SocialPlayer> {
  WebViewController? _web;
  VideoPlayerController? _video;
  bool _loading = true;
  String? _leaving;

  String? get _videoFile => widget.link.directVideo
      ? widget.link.url
      : (widget.link.canEmbed ? null : widget.info.videoUrl);

  @override
  void initState() {
    super.initState();
    if (widget.link.directImage && !widget.page) {
      _loading = false;
      return;
    }
    final file = widget.page ? null : _videoFile;
    if (file != null) {
      final v = VideoPlayerController.networkUrl(Uri.parse(file));
      _video = v;
      unawaited(
        v
            .initialize()
            .then((_) {
              if (!mounted) return;
              unawaited(v.setLooping(true));
              unawaited(v.play());
              setState(() => _loading = false);
            })
            .catchError((Object _) {
              if (mounted) setState(() => _loading = false);
            }),
      );
      return;
    }
    if (!socialEmbedSupported) return;
    final params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    final page = widget.page || !widget.link.canEmbed;
    final start = page
        ? Uri.tryParse(widget.info.resolvedUrl ?? widget.link.url)
        : null;
    final web = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF000000))
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onNavigationRequest: (r) {
            if (!r.isMainFrame ||
                r.url.startsWith('about:') ||
                r.url.startsWith(socialEmbedOrigin)) {
              return NavigationDecision.navigate;
            }
            // A page viewed in Prism may move around its own site.
            final u = Uri.tryParse(r.url);
            if (page &&
                u != null &&
                (u.scheme == 'https' || u.scheme == 'http'))
              return NavigationDecision.navigate;
            // Anything else (app links, "watch on …") waits for a tap.
            if (mounted) setState(() => _leaving = r.url);
            return NavigationDecision.prevent;
          },
        ),
      );
    final platform = web.platform;
    if (platform is AndroidWebViewController) {
      unawaited(platform.setMediaPlaybackRequiresUserGesture(false));
    }
    if (page && start != null) {
      unawaited(web.loadRequest(start));
    } else if (widget.link.embedUrl != null) {
      unawaited(
        web.loadHtmlString(
          socialEmbedHtml(widget.link.embedUrl!),
          baseUrl: socialEmbedOrigin,
        ),
      );
    }
    _web = web;
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    // Stop any sound before the view goes away.
    unawaited(_web?.loadRequest(Uri.parse('about:blank')).catchError((_) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget body;
    if (widget.link.directImage && !widget.page) {
      body = InteractiveViewer(
        child: Image.network(widget.link.url, fit: BoxFit.contain),
      );
    } else if (_video != null) {
      final v = _video!;
      body = v.value.isInitialized
          ? GestureDetector(
              onTap: () =>
                  setState(() => v.value.isPlaying ? v.pause() : v.play()),
              child: Center(
                child: AspectRatio(
                  aspectRatio: v.value.aspectRatio,
                  child: VideoPlayer(v),
                ),
              ),
            )
          : const SizedBox.expand();
    } else if (_web != null) {
      body = WebViewWidget(controller: _web!);
    } else {
      body = Center(
        child: Text(
          tr(
            context,
            'Playing here isn’t available on this device.',
            'No se puede reproducir aquí en este dispositivo.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
      );
    }
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          body,
          if (_loading && (_web != null || _video != null))
            Center(child: PrismSpinner(color: cs.primary)),
          if (_leaving != null)
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Material(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(
                            context,
                            'This wants to open outside Prism.',
                            'Esto quiere abrirse fuera de Prism.',
                          ),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      PrismButton(
                        label: tr(context, 'Open', 'Abrir'),
                        density: PrismControlDensity.compact,
                        onPressed: () {
                          final u = _leaving!;
                          setState(() => _leaving = null);
                          unawaited(openLinkOutside(context, u));
                        },
                      ),
                      PrismIconButton(
                        icon: PhosphorIcons.x(),
                        size: 32,
                        iconSize: 14,
                        tooltip: tr(context, 'Stay here', 'Quedarse aquí'),
                        onPressed: () => setState(() => _leaving = null),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Shows [url] full screen inside Prism: the embedded player, or the page
/// itself for sites that have none.
Future<void> showSocialViewer(BuildContext context, String url) {
  if (!socialEmbedSupported) return openLinkOutside(context, url);
  return PrismSheet.showFullScreen<void>(
    context: context,
    builder: (_, _) => _SocialViewer(url: url),
  );
}

class _SocialViewer extends ConsumerWidget {
  const _SocialViewer({required this.url});
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final resolved = ref.watch(resolvedLinkProvider(url)).value;
    final link = resolved?.link ?? SocialLink.parse(url);
    final info = resolved?.info ?? LinkInfo(url: url);
    final page = !link.canEmbed && info.videoUrl == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Icon(
                socialSiteIcon(link.site),
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  info.title ?? link.site.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              PrismIconButton(
                icon: PhosphorIcons.arrowSquareOut(),
                tooltip: tr(
                  context,
                  'Open outside Prism',
                  'Abrir fuera de Prism',
                ),
                onPressed: () => openLinkOutside(context, url),
              ),
              PrismIconButton(
                icon: PhosphorIcons.x(),
                tooltip: tr(context, 'Close', 'Cerrar'),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
        Expanded(
          child: SocialPlayer(
            key: ValueKey('$url:${link.canEmbed}'),
            link: link,
            info: info,
            page: page,
          ),
        ),
      ],
    );
  }
}
