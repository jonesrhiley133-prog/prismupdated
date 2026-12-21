import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// What Prism can do with a music source. Nothing is claimed that Prism
/// can't actually do: services without a supported route for something
/// say so, and offer the closest thing that works.
class MxCaps {
  const MxCaps({
    this.playsInPrism = false,
    this.links = false,
    this.linkDetails = false,
    this.searchOut = false,
    this.historyFile = false,
    this.historyOnline = false,
    this.playlistFile = false,
    this.account = false,
    this.embed = false,
    this.otherApp = false,
    this.api = false,
  });

  /// Audio plays in Prism's own player.
  final bool playsInPrism;

  /// Song links can be saved and opened in the service.
  final bool links;

  /// Title, artist and cover are filled in from a link (public oEmbed).
  final bool linkDetails;

  /// Search opens in the service.
  final bool searchOut;

  /// Listening history can be imported from the service's export file.
  final bool historyFile;

  /// Listening history can be fetched with just a public username.
  final bool historyOnline;

  /// Playlists can be imported from a file.
  final bool playlistFile;

  /// Signing in to an account (needs a registered developer app).
  final bool account;

  /// Plays inside Prism through the service's official embedded player.
  final bool embed;

  /// Its Android app's listening can be recorded (notification access).
  final bool otherApp;

  /// Search, exact lengths and playlist import with your own API key.
  final bool api;
}

class MxSource {
  const MxSource({required this.key, required this.name, required this.icon, required this.color, required this.caps, this.hosts = const [], this.search, this.noteEn = '', this.noteEs = ''});

  final String key;
  final String name;
  final IconData icon;
  final Color color;
  final MxCaps caps;

  /// Web hosts whose links belong to this source.
  final List<String> hosts;

  /// Search address, with {q} for the query.
  final String? search;

  /// What works and what doesn't, in plain words.
  final String noteEn;
  final String noteEs;

  Uri? searchUri(String q) => search == null ? null : Uri.parse(search!.replaceAll('{q}', Uri.encodeQueryComponent(q)));
}

const mxSources = <MxSource>[
  MxSource(
    key: 'local',
    name: 'Local files',
    icon: Icons.folder_rounded,
    color: Color(0xFF8E9AAF),
    caps: MxCaps(playsInPrism: true, playlistFile: true),
    noteEn: 'Audio files on this device. Prism keeps its own copy, plays them offline and times every listen.',
    noteEs: 'Archivos de audio en este dispositivo. Prism guarda su propia copia, los reproduce sin conexión y cronometra cada escucha.',
  ),
  MxSource(
    key: 'device',
    name: 'On this phone',
    icon: Icons.smartphone_rounded,
    color: Color(0xFF7FA7C9),
    caps: MxCaps(playsInPrism: true),
    noteEn: 'Music already on this Android phone, found automatically once you allow access. Nothing is copied: songs play from where they are, offline, and every listen is timed.',
    noteEs: 'La música que ya está en este teléfono Android, encontrada sola cuando permites el acceso. No se copia nada: suenan desde donde están, sin conexión, y cada escucha se cronometra.',
  ),
  MxSource(
    key: 'stream',
    name: 'Audio streams',
    icon: Icons.radio_rounded,
    color: Color(0xFF5FB49C),
    caps: MxCaps(playsInPrism: true, links: true),
    noteEn: 'Internet radio and other direct audio addresses (MP3, AAC, Ogg, HLS). They play in Prism and are timed like local files.',
    noteEs: 'Radio por internet y otras direcciones de audio directas (MP3, AAC, Ogg, HLS). Se reproducen en Prism y se cronometran como los archivos locales.',
  ),
  MxSource(
    key: 'youtubeMusic',
    name: 'YouTube Music',
    icon: Icons.play_circle_fill_rounded,
    color: Color(0xFFFF4E45),
    hosts: ['music.youtube.com'],
    search: 'https://music.youtube.com/search?q={q}',
    caps: MxCaps(links: true, linkDetails: true, searchOut: true, historyFile: true, embed: true, otherApp: true, api: true),
    noteEn:
        'YouTube Music has no public API of its own, but its songs are YouTube videos: saved links play in Prism through YouTube’s embedded player. On Android, Prism can also record what you play in the YouTube Music app. Import older history from Google Takeout.',
    noteEs:
        'YouTube Music no tiene API pública propia, pero sus canciones son vídeos de YouTube: los enlaces guardados suenan en Prism con el reproductor integrado de YouTube. En Android, Prism también puede registrar lo que escuchas en la app de YouTube Music. Importa el historial anterior desde Google Takeout.',
  ),
  MxSource(
    key: 'youtube',
    name: 'YouTube',
    icon: Icons.smart_display_rounded,
    color: Color(0xFFFF0033),
    hosts: ['youtube.com', 'www.youtube.com', 'm.youtube.com', 'youtu.be'],
    search: 'https://www.youtube.com/results?search_query={q}',
    caps: MxCaps(links: true, linkDetails: true, searchOut: true, historyFile: true, embed: true, otherApp: true, api: true),
    noteEn:
        'Music videos, live sets and covers play in Prism through YouTube’s embedded player (screen on, as YouTube requires). Add your own API key to search YouTube from Prism, get exact lengths and import playlists. Watch history comes from Google Takeout; the API doesn’t offer it.',
    noteEs:
        'Videoclips, directos y versiones suenan en Prism con el reproductor integrado de YouTube (con la pantalla encendida, como exige YouTube). Añade tu propia clave de API para buscar en YouTube desde Prism, obtener duraciones exactas e importar listas. El historial viene de Google Takeout; la API no lo ofrece.',
  ),
  MxSource(
    key: 'soundcloud',
    name: 'SoundCloud',
    icon: Icons.cloud_rounded,
    color: Color(0xFFFF7700),
    hosts: ['soundcloud.com', 'on.soundcloud.com', 'm.soundcloud.com'],
    search: 'https://soundcloud.com/search?q={q}',
    caps: MxCaps(links: true, linkDetails: true, searchOut: true, embed: true, otherApp: true),
    noteEn:
        'Tracks, mixes and sets play in Prism through SoundCloud’s embedded player, and links fill in their details. On Android, Prism can also record what you play in the SoundCloud app. Signing in needs SoundCloud API access, which isn’t open to new apps.',
    noteEs:
        'Pistas, mezclas y sets suenan en Prism con el reproductor integrado de SoundCloud, y los enlaces rellenan sus datos. En Android, Prism también puede registrar lo que escuchas en la app de SoundCloud. Iniciar sesión necesita acceso a la API de SoundCloud, que no está abierto a apps nuevas.',
  ),
  MxSource(
    key: 'spotify',
    name: 'Spotify',
    icon: Icons.graphic_eq_rounded,
    color: Color(0xFF1ED760),
    hosts: ['open.spotify.com', 'spotify.link'],
    search: 'https://open.spotify.com/search/{q}',
    caps: MxCaps(links: true, linkDetails: true, searchOut: true, historyFile: true, otherApp: true),
    noteEn: 'Songs open in Spotify. On Android, Prism can record what you play in the Spotify app. Import your full listening history from Spotify’s data export (Account › Privacy). Signing in needs a Spotify developer app, which isn’t set up yet.',
    noteEs:
        'Las canciones se abren en Spotify. En Android, Prism puede registrar lo que escuchas en la app de Spotify. Importa todo tu historial desde la exportación de datos de Spotify (Cuenta › Privacidad). Iniciar sesión necesita una app de desarrollador de Spotify, que aún no está configurada.',
  ),
  MxSource(
    key: 'appleMusic',
    name: 'Apple Music',
    icon: Icons.music_note_rounded,
    color: Color(0xFFFA2D48),
    hosts: ['music.apple.com'],
    search: 'https://music.apple.com/search?term={q}',
    caps: MxCaps(links: true, searchOut: true, otherApp: true),
    noteEn: 'Links open in Apple Music. Fill in the song details yourself. On Android, Prism can record what you play in the Apple Music app.',
    noteEs: 'Los enlaces se abren en Apple Music. Rellena tú los datos de la canción. En Android, Prism puede registrar lo que escuchas en la app de Apple Music.',
  ),
  MxSource(
    key: 'bandcamp',
    name: 'Bandcamp',
    icon: Icons.album_rounded,
    color: Color(0xFF1DA0C3),
    hosts: ['bandcamp.com'],
    search: 'https://bandcamp.com/search?q={q}',
    caps: MxCaps(links: true, searchOut: true),
    noteEn: 'Links open in Bandcamp. Files you’ve bought and downloaded can be added as local files.',
    noteEs: 'Los enlaces se abren en Bandcamp. Los archivos que compres y descargues se pueden añadir como archivos locales.',
  ),
  MxSource(
    key: 'deezer',
    name: 'Deezer',
    icon: Icons.equalizer_rounded,
    color: Color(0xFFA238FF),
    hosts: ['deezer.com', 'www.deezer.com', 'deezer.page.link'],
    search: 'https://www.deezer.com/search/{q}',
    caps: MxCaps(links: true, searchOut: true, otherApp: true),
    noteEn: 'Links open in Deezer. On Android, Prism can record what you play in the Deezer app.',
    noteEs: 'Los enlaces se abren en Deezer. En Android, Prism puede registrar lo que escuchas en la app de Deezer.',
  ),
  MxSource(
    key: 'app',
    name: 'Other apps',
    icon: Icons.phone_android_rounded,
    color: Color(0xFF7C8BA1),
    caps: MxCaps(otherApp: true),
    noteEn: 'Music played in other apps you choose on this Android device, such as Tidal, Amazon Music or your phone’s own player.',
    noteEs: 'Música de otras apps que elijas en este dispositivo Android, como Tidal, Amazon Music o el reproductor del teléfono.',
  ),
  MxSource(
    key: 'lastfm',
    name: 'Last.fm',
    icon: Icons.history_rounded,
    color: Color(0xFFD51007),
    hosts: ['last.fm', 'www.last.fm'],
    caps: MxCaps(historyFile: true),
    noteEn: 'Import scrobbles from a Last.fm CSV export (artist, album, track, date).',
    noteEs: 'Importa scrobbles desde una exportación CSV de Last.fm (artista, álbum, pista, fecha).',
  ),
  MxSource(
    key: 'listenbrainz',
    name: 'ListenBrainz',
    icon: Icons.hub_rounded,
    color: Color(0xFF353070),
    hosts: ['listenbrainz.org'],
    caps: MxCaps(historyFile: true, historyOnline: true),
    noteEn: 'Fetch public listens with just your username, or import a ListenBrainz export file. No password needed.',
    noteEs: 'Trae tus escuchas públicas solo con tu nombre de usuario, o importa un archivo de exportación de ListenBrainz. Sin contraseña.',
  ),
];

MxSource mxSource(String key) => mxSources.firstWhere(
  (s) => s.key == key,
  orElse: () => MxSource(key: key, name: key, icon: Icons.link_rounded, color: const Color(0xFF8E9AAF), caps: const MxCaps(links: true)),
);

const _audioExt = ['.mp3', '.aac', '.m4a', '.ogg', '.oga', '.opus', '.flac', '.wav', '.m3u8', '.pls'];

/// Which source a web address belongs to ('stream' for direct audio,
/// null when it isn't a web address at all).
String? detectSource(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) return null;
  final host = uri.host.toLowerCase();
  for (final s in mxSources) {
    for (final h in s.hosts) {
      if (host == h || host.endsWith('.$h')) return s.key;
    }
  }
  final path = uri.path.toLowerCase();
  if (_audioExt.any(path.endsWith)) return 'stream';
  return 'link';
}

/// Details a public oEmbed endpoint gives for a link.
class LinkDetails {
  const LinkDetails({this.title = '', this.artist = '', this.thumbnail});
  final String title;
  final String artist;
  final String? thumbnail;
}

Uri? _oembed(String source, String url) => switch (source) {
  'youtube' || 'youtubeMusic' => Uri.https('www.youtube.com', '/oembed', {'url': url.replaceFirst('music.youtube.com', 'www.youtube.com'), 'format': 'json'}),
  'soundcloud' => Uri.https('soundcloud.com', '/oembed', {'url': url, 'format': 'json'}),
  'spotify' => Uri.https('open.spotify.com', '/oembed', {'url': url}),
  _ => null,
};

/// Splits "Song by Artist" (SoundCloud) and "Artist - Song" (YouTube) titles.
LinkDetails parseLinkTitle(String source, String rawTitle, String author) {
  var title = rawTitle.trim(), artist = author.trim();
  if (source == 'soundcloud') {
    final i = title.lastIndexOf(' by ');
    if (i > 0) {
      artist = title.substring(i + 4).trim();
      title = title.substring(0, i).trim();
    }
  } else if (source == 'youtube' || source == 'youtubeMusic') {
    final m = RegExp(r'^(.+?)\s+[-–—]\s+(.+)$').firstMatch(title);
    if (m != null) {
      artist = m.group(1)!.trim();
      title = m.group(2)!.trim();
    } else {
      artist = artist.replaceFirst(RegExp(r'\s*-\s*Topic$'), '').replaceFirst(RegExp(r'VEVO$'), '');
    }
    title = title.replaceAll(RegExp(r'\s*[\(\[](official (music )?video|official audio|lyrics?( video)?|visualizer|audio)[\)\]]', caseSensitive: false), '').trim();
  }
  return LinkDetails(title: title, artist: artist);
}

/// Looks up a link's title, artist and cover. Only the link itself is sent
/// to the service, never anything about the system.
Future<(LinkDetails, Uint8List?)> fetchLinkDetails(String source, String url, {http.Client? client}) async {
  final api = _oembed(source, url);
  if (api == null) return (const LinkDetails(), null);
  final c = client ?? http.Client();
  try {
    final res = await c.get(api).timeout(const Duration(seconds: 8));
    if (res.statusCode != 200) return (const LinkDetails(), null);
    final j = jsonDecode(res.body);
    if (j is! Map) return (const LinkDetails(), null);
    final d = parseLinkTitle(source, '${j['title'] ?? ''}', '${j['author_name'] ?? ''}');
    final thumb = j['thumbnail_url'] is String ? j['thumbnail_url'] as String : null;
    Uint8List? art;
    if (thumb != null) {
      try {
        final img = await c.get(Uri.parse(thumb)).timeout(const Duration(seconds: 8));
        if (img.statusCode == 200 && img.bodyBytes.length < 2000000) art = img.bodyBytes;
      } catch (_) {}
    }
    return (LinkDetails(title: d.title, artist: d.artist, thumbnail: thumb), art);
  } catch (_) {
    return (const LinkDetails(), null);
  } finally {
    if (client == null) c.close();
  }
}
