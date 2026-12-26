import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/services/logging/logger.dart';

/// The app's icons, named for what they mean.
///
/// Each stands for an SF Symbol. Apple doesn't allow its symbols to be
/// bundled, so the phone draws them and [SFIcon] shows the result. The glyph
/// here is only the stand-in for when that isn't possible.
abstract final class SF {
  static const check = CupertinoIcons.checkmark;
  static const close = CupertinoIcons.xmark;
  static const clear = CupertinoIcons.xmark_circle_fill;
  static const sync = CupertinoIcons.arrow_2_circlepath;
  static const puzzle = CupertinoIcons.square_stack_3d_up;
  static const alert = CupertinoIcons.exclamationmark_circle;
  static const search = CupertinoIcons.search;
  static const refresh = CupertinoIcons.arrow_clockwise;
  static const chevronRight = CupertinoIcons.chevron_right;
  static const sliders = CupertinoIcons.slider_horizontal_3;
  static const searchNone = CupertinoIcons.doc_text_search;
  static const play = CupertinoIcons.play_fill;
  static const plus = CupertinoIcons.plus;
  static const info = CupertinoIcons.info_circle;
  static const imageSearch = CupertinoIcons.camera_viewfinder;
  static const history = CupertinoIcons.time;
  static const chevronDown = CupertinoIcons.chevron_down;
  static const chevronUpDown = CupertinoIcons.chevron_up_chevron_down;
  static const chevronUp = CupertinoIcons.chevron_up;
  static const collapse = CupertinoIcons.chevron_compact_up;
  static const download = CupertinoIcons.arrow_down_to_line;
  static const downloads = CupertinoIcons.arrow_down_circle;
  static const logs = CupertinoIcons.doc_plaintext;
  static const more = CupertinoIcons.ellipsis;
  static const cloud = CupertinoIcons.cloud;
  static const arrowRight = CupertinoIcons.arrow_right;
  static const videos = CupertinoIcons.play_rectangle;
  static const palette = CupertinoIcons.paintbrush;
  static const trash = CupertinoIcons.trash;
  static const storage = CupertinoIcons.archivebox;
  static const sparkles = CupertinoIcons.sparkles;
  static const eyeOff = CupertinoIcons.eye_slash;
  static const eye = CupertinoIcons.eye;
  static const globeSearch = CupertinoIcons.globe;
  static const network = CupertinoIcons.antenna_radiowaves_left_right;
  static const star = CupertinoIcons.star;
  static const starFill = CupertinoIcons.star_fill;
  static const sort = CupertinoIcons.sort_down;
  static const clock = CupertinoIcons.clock;
  static const playCircle = CupertinoIcons.play_circle;
  static const playCircleFill = CupertinoIcons.play_circle_fill;
  static const pauseCircle = CupertinoIcons.pause_circle;
  static const film = CupertinoIcons.film;
  static const link = CupertinoIcons.link;
  static const compose = CupertinoIcons.square_pencil;
  static const copy = CupertinoIcons.doc_on_doc;
  static const cloudOff = CupertinoIcons.bolt_horizontal_circle;
  static const bookmarks = CupertinoIcons.square_stack;
  static const bookmarkFill = CupertinoIcons.bookmark_fill;
  static const aspect = CupertinoIcons.rectangle;
  static const warning = CupertinoIcons.exclamationmark_triangle;
  static const list = CupertinoIcons.list_bullet;
  static const shield = CupertinoIcons.checkmark_shield;
  static const swap = CupertinoIcons.arrow_right_arrow_left;
  static const speed = CupertinoIcons.speedometer;
  static const next = CupertinoIcons.forward_end_fill;
  static const smile = CupertinoIcons.smiley;
  static const flask = CupertinoIcons.lab_flask;
  static const reset = CupertinoIcons.arrow_counterclockwise;
  static const person = CupertinoIcons.person;
  static const personCircle = CupertinoIcons.person_crop_circle;
  static const pause = CupertinoIcons.pause_fill;
  static const openOut = CupertinoIcons.arrow_up_right_square;
  static const playlist = CupertinoIcons.music_note_list;
  static const login = CupertinoIcons.arrow_right_square;
  static const logout = CupertinoIcons.square_arrow_left;
  static const help = CupertinoIcons.question_circle;
  static const grid = CupertinoIcons.square_grid_2x2;
  static const forward = CupertinoIcons.forward_fill;
  static const rewind = CupertinoIcons.backward_fill;
  static const pencil = CupertinoIcons.pencil;
  static const checkFill = CupertinoIcons.checkmark_circle_fill;
  static const checkCircle = CupertinoIcons.checkmark_circle;
  static const server = CupertinoIcons.rectangle_stack;
  static const devices = CupertinoIcons.device_laptop;
  static const document = CupertinoIcons.doc_text;
  static const dataSaver = CupertinoIcons.chart_pie;
  static const paste = CupertinoIcons.doc_on_clipboard;
  static const code = CupertinoIcons.chevron_left_slash_chevron_right;
  static const chat = CupertinoIcons.bubble_left;
  static const chats = CupertinoIcons.bubble_left_bubble_right;
  static const cast = CupertinoIcons.tv;
  static const bug = CupertinoIcons.ant;
  static const photo = CupertinoIcons.photo;
  static const photos = CupertinoIcons.photo_on_rectangle;
  static const photoAdd = CupertinoIcons.photo_fill_on_rectangle_fill;
  static const camera = CupertinoIcons.camera;
  static const block = CupertinoIcons.nosign;
  static const arrowUp = CupertinoIcons.arrow_up;
  static const arrowDown = CupertinoIcons.arrow_down;
  static const back = CupertinoIcons.chevron_left;
  static const plusCircle = CupertinoIcons.plus_circle;
  static const minusCircle = CupertinoIcons.minus_circle;
  static const branch = CupertinoIcons.arrow_branch;
  static const zoomIn = CupertinoIcons.zoom_in;
  static const signal = CupertinoIcons.dot_radiowaves_left_right;
  static const wifiOff = CupertinoIcons.wifi_slash;
  static const wave = CupertinoIcons.hand_raised;
  static const key = CupertinoIcons.lock_shield;
  static const volumeHigh = CupertinoIcons.speaker_3_fill;
  static const volumeLow = CupertinoIcons.speaker_1_fill;
  static const volumeOff = CupertinoIcons.speaker_slash_fill;
  static const videoOff = CupertinoIcons.video_camera;
  static const update = CupertinoIcons.arrow_clockwise_circle;
  static const title = CupertinoIcons.textformat;
  static const timer = CupertinoIcons.timer;
  static const syncProblem = CupertinoIcons.exclamationmark_octagon;
  static const swipe = CupertinoIcons.hand_draw;
  static const stop = CupertinoIcons.stop_fill;
  static const gear = CupertinoIcons.gear_alt;
  static const scanner = CupertinoIcons.barcode;
  static const save = CupertinoIcons.tray_arrow_down;
  static const router = CupertinoIcons.wifi;
  static const back10 = CupertinoIcons.gobackward_10;
  static const forward10 = CupertinoIcons.goforward_10;
  static const printer = CupertinoIcons.printer;
  static const people = CupertinoIcons.person_2;
  static const groups = CupertinoIcons.person_3;
  static const arrowUpLeft = CupertinoIcons.arrow_up_left;
  static const location = CupertinoIcons.location;
  static const book = CupertinoIcons.book;
  static const chip = CupertinoIcons.cube_box;
  static const lock = CupertinoIcons.lock;
  static const unlock = CupertinoIcons.lock_open;
  static const bulb = CupertinoIcons.lightbulb;
  static const lan = CupertinoIcons.link_circle;
  static const share = CupertinoIcons.share;
  static const home = CupertinoIcons.house;
  static const headphones = CupertinoIcons.headphones;
  static const agree = CupertinoIcons.hand_thumbsup;
  static const fullscreen = CupertinoIcons.fullscreen;
  static const fullscreenExit = CupertinoIcons.fullscreen_exit;
  static const quote = CupertinoIcons.text_quote;
  static const app = CupertinoIcons.app;
  static const filterOff = CupertinoIcons.line_horizontal_3_decrease_circle;
  static const file = CupertinoIcons.folder;
  static const heartFill = CupertinoIcons.heart_fill;
  static const heart = CupertinoIcons.heart;
  static const drag = CupertinoIcons.line_horizontal_3;
  static const calendar = CupertinoIcons.calendar;
  static const moon = CupertinoIcons.moon;
  static const contrast = CupertinoIcons.circle_lefthalf_fill;
  static const cloudUpload = CupertinoIcons.cloud_upload;
  static const clearAll = CupertinoIcons.text_badge_xmark;
  static const checklist = CupertinoIcons.text_badge_checkmark;
  static const sunHigh = CupertinoIcons.sun_max_fill;
  static const sunLow = CupertinoIcons.sun_min_fill;
  static const balance = CupertinoIcons.doc_append;
  static const motion = CupertinoIcons.layers_alt;
  static const sidebar = CupertinoIcons.sidebar_right;
  static const tabDiscover = CupertinoIcons.tv_fill;
  static const tabLibrary = CupertinoIcons.rectangle_stack_fill;
  static const tabSettings = CupertinoIcons.gear_alt_fill;
  static const library = CupertinoIcons.rectangle_on_rectangle;
  static const libraryEmpty = CupertinoIcons.rectangle_stack_badge_plus;
  static const bell = CupertinoIcons.bell;
  static const bellFill = CupertinoIcons.bell_fill;
  static const sortCircle = CupertinoIcons.line_horizontal_3_decrease;

  /// The ones that also exist as [SFIcon.onButton].
  static const onButtons = [
    plus,
    playCircle,
    bookmarkFill,
    pauseCircle,
    check,
    block,
  ];

  /// SF Symbol names.
  static final Map<IconData, String> names = {
    check: 'checkmark',
    close: 'xmark',
    clear: 'xmark.circle.fill',
    sync: 'arrow.triangle.2.circlepath',
    puzzle: 'puzzlepiece.extension',
    alert: 'exclamationmark.circle',
    search: 'magnifyingglass',
    refresh: 'arrow.clockwise',
    chevronRight: 'chevron.right',
    sliders: 'slider.horizontal.3',
    searchNone: 'text.magnifyingglass',
    play: 'play.fill',
    plus: 'plus',
    info: 'info.circle',
    imageSearch: 'camera.viewfinder',
    history: 'clock.arrow.circlepath',
    chevronDown: 'chevron.down',
    chevronUpDown: 'chevron.up.chevron.down',
    chevronUp: 'chevron.up',
    collapse: 'rectangle.compress.vertical',
    download: 'arrow.down.to.line',
    downloads: 'arrow.down.circle',
    logs: 'list.bullet.rectangle',
    more: 'ellipsis',
    cloud: 'icloud',
    arrowRight: 'arrow.right',
    videos: 'play.rectangle.on.rectangle',
    palette: 'paintpalette',
    trash: 'trash',
    storage: 'internaldrive',
    sparkles: 'sparkles',
    eyeOff: 'eye.slash',
    eye: 'eye',
    globeSearch: 'globe',
    network: 'network',
    star: 'star',
    starFill: 'star.fill',
    sort: 'arrow.up.arrow.down',
    clock: 'clock',
    playCircle: 'play.circle',
    playCircleFill: 'play.circle.fill',
    pauseCircle: 'pause.circle',
    film: 'film',
    link: 'link',
    compose: 'square.and.pencil',
    copy: 'doc.on.doc',
    cloudOff: 'icloud.slash',
    bookmarks: 'bookmark',
    bookmarkFill: 'bookmark.fill',
    aspect: 'aspectratio',
    warning: 'exclamationmark.triangle',
    list: 'list.bullet',
    shield: 'checkmark.shield',
    swap: 'arrow.left.arrow.right',
    speed: 'gauge.with.dots.needle.67percent',
    next: 'forward.end.fill',
    smile: 'face.smiling',
    flask: 'flask',
    reset: 'arrow.counterclockwise',
    person: 'person',
    personCircle: 'person.crop.circle',
    pause: 'pause.fill',
    openOut: 'arrow.up.forward.app',
    playlist: 'list.triangle',
    login: 'rectangle.portrait.and.arrow.right',
    logout: 'rectangle.portrait.and.arrow.forward',
    help: 'questionmark.circle',
    grid: 'square.grid.2x2',
    forward: 'forward.fill',
    rewind: 'backward.fill',
    pencil: 'pencil',
    checkFill: 'checkmark.circle.fill',
    checkCircle: 'checkmark.circle',
    server: 'server.rack',
    devices: 'laptopcomputer.and.iphone',
    document: 'doc.text',
    dataSaver: 'chart.pie',
    paste: 'doc.on.clipboard',
    code: 'chevron.left.forwardslash.chevron.right',
    chat: 'bubble.left',
    chats: 'bubble.left.and.bubble.right',
    cast: 'tv.badge.wifi',
    bug: 'ladybug',
    photo: 'photo',
    photos: 'photo.on.rectangle',
    photoAdd: 'photo.badge.plus',
    camera: 'camera',
    block: 'nosign',
    arrowUp: 'arrow.up',
    arrowDown: 'arrow.down',
    back: 'chevron.left',
    plusCircle: 'plus.circle',
    minusCircle: 'minus.circle',
    branch: 'arrow.triangle.branch',
    zoomIn: 'plus.magnifyingglass',
    signal: 'dot.radiowaves.left.and.right',
    wifiOff: 'wifi.slash',
    wave: 'hand.wave',
    key: 'key',
    volumeHigh: 'speaker.wave.3.fill',
    volumeLow: 'speaker.wave.1.fill',
    volumeOff: 'speaker.slash.fill',
    videoOff: 'video.slash',
    update: 'arrow.clockwise.circle',
    title: 'textformat',
    timer: 'timer',
    syncProblem: 'exclamationmark.arrow.triangle.2.circlepath',
    swipe: 'hand.draw',
    stop: 'stop.fill',
    gear: 'gearshape',
    scanner: 'scanner',
    save: 'square.and.arrow.down',
    router: 'wifi.router',
    back10: 'gobackward.10',
    forward10: 'goforward.10',
    printer: 'printer',
    people: 'person.2',
    groups: 'person.3',
    arrowUpLeft: 'arrow.up.left',
    location: 'location',
    book: 'book',
    chip: 'cpu',
    lock: 'lock',
    unlock: 'lock.open',
    bulb: 'lightbulb',
    lan: 'cable.connector',
    share: 'square.and.arrow.up',
    home: 'house',
    headphones: 'headphones',
    agree: 'hand.thumbsup',
    fullscreen: 'arrow.up.left.and.arrow.down.right',
    fullscreenExit: 'arrow.down.right.and.arrow.up.left',
    quote: 'text.quote',
    app: 'app',
    filterOff: 'line.3.horizontal.decrease.circle',
    file: 'folder',
    heartFill: 'heart.fill',
    heart: 'heart',
    drag: 'line.3.horizontal',
    calendar: 'calendar',
    moon: 'moon',
    contrast: 'circle.lefthalf.filled',
    cloudUpload: 'icloud.and.arrow.up',
    clearAll: 'text.badge.xmark',
    checklist: 'checklist',
    sunHigh: 'sun.max.fill',
    sunLow: 'sun.min.fill',
    balance: 'scale.3d',
    motion: 'square.stack.3d.forward.dottedline',
    sidebar: 'sidebar.right',
    tabDiscover: 'sparkles.tv.fill',
    tabLibrary: 'rectangle.stack.fill',
    tabSettings: 'gearshape.fill',
    library: 'rectangle.stack',
    libraryEmpty: 'rectangle.stack.badge.plus',
    bell: 'bell',
    bellFill: 'bell.fill',
    sortCircle: 'line.3.horizontal.decrease.circle.fill',
  };
}

/// SF Symbols drawn by iOS, kept as masks to be tinted when shown.
abstract final class SymbolStore {
  static const channel = MethodChannel('starumi/symbols');

  /// Drawn once at this size, large enough to stay sharp when scaled.
  static const pointSize = 34.0;
  static const _pixels = 3.0;

  static final Map<IconData, ui.Image> _images = {};

  /// The same as the system draws them on its round buttons, which is heavier
  /// and larger.
  static final Map<IconData, ui.Image> _onButtons = {};

  static ui.Image? of(IconData icon, {bool onButton = false}) =>
      (onButton ? _onButtons : _images)[icon];

  /// Symbols iOS did not recognise, for tests on a simulator.
  static final Set<String> missing = {};

  /// Call once before the first frame.
  static Future<void> load() async {
    try {
      await Future.wait([
        _draw(SF.names.keys, _images),
        _draw(SF.onButtons, _onButtons, onButton: true),
      ]);
      if (missing.isNotEmpty) {
        KazumiLogger().w('Symbols: not on this iOS version: $missing');
      }
    } on MissingPluginException {
      // Tests and other platforms use the stand-ins.
    } catch (e) {
      KazumiLogger().w('Symbols: using stand-ins', error: e);
    }
  }

  static Future<void> _draw(Iterable<IconData> icons, Map<IconData, ui.Image> to,
      {bool onButton = false}) async {
    final drawn = await channel.invokeMapMethod<String, Uint8List>('render', {
      'names': [for (final icon in icons) SF.names[icon]!],
      'size': pointSize,
      'scale': _pixels,
      'onButton': onButton,
    });
    if (drawn == null) return;
    await Future.wait([
      for (final icon in icons)
        if (drawn[SF.names[icon]] case final bytes?)
          _decode(bytes).then((image) => to[icon] = image)
        else
          Future.sync(() => missing.add(SF.names[icon]!)),
    ]);
  }

  static Future<ui.Image> _decode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }
}

/// Used like [Icon], but shows the SF Symbol.
class SFIcon extends StatelessWidget {
  const SFIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.shadows,
  }) : _onButton = false;

  /// Matches the symbol on a round system button that is [size] across.
  const SFIcon.onButton(
    this.icon, {
    super.key,
    required double this.size,
    this.color,
  })  : semanticLabel = null,
        shadows = null,
        _onButton = true;

  /// Point size of the symbol on a round button, as a part of its diameter.
  static const buttonScale = 0.41;

  final bool _onButton;
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final image =
        icon == null ? null : SymbolStore.of(icon!, onButton: _onButton);
    final theme = IconTheme.of(context);
    final box = size ?? theme.size ?? 24;
    if (image == null) {
      return Icon(
        icon,
        size: box * (_onButton ? 0.6 : 0.92),
        color: color,
        semanticLabel: semanticLabel,
        shadows: shadows,
      );
    }
    final tint = (color ?? theme.color ?? Colors.white).withValues(
      alpha: (color ?? theme.color ?? Colors.white).a * (theme.opacity ?? 1),
    );
    return Semantics(
      label: semanticLabel,
      image: semanticLabel != null,
      child: SizedBox.square(
        dimension: box,
        // Alert boxes stretch their icon to the full width; like [Icon], this
        // stays its own size in the middle.
        child: Center(
          child: SizedBox.square(
            dimension: box,
            child: CustomPaint(
              painter: _SymbolPainter(
                image,
                box * (_onButton ? buttonScale : 0.8),
                tint,
                shadows ?? const [],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SymbolPainter extends CustomPainter {
  _SymbolPainter(this.image, this.points, this.color, this.shadows);

  final ui.Image image;

  /// The symbol's point size.
  final double points;
  final Color color;
  final List<Shadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final source =
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    // Symbols share one point size, so small ones stay small. Wide ones may
    // use a little more than the box, as they do in Apple's own rows.
    final natural = points / SymbolStore.pointSize / SymbolStore._pixels;
    final widest = size.width * 1.12 / source.width;
    final scale = natural < widest ? natural : widest;
    final target = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: source.width * scale,
      height: source.height * scale,
    );
    for (final shadow in shadows) {
      canvas.drawImageRect(
        image,
        source,
        target.shift(shadow.offset),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..imageFilter = ui.ImageFilter.blur(
              sigmaX: shadow.blurSigma, sigmaY: shadow.blurSigma)
          ..colorFilter = ColorFilter.mode(shadow.color, BlendMode.srcIn),
      );
    }
    canvas.drawImageRect(
      image,
      source,
      target,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = ColorFilter.mode(color, BlendMode.srcIn),
    );
  }

  @override
  bool shouldRepaint(_SymbolPainter old) =>
      old.image != image ||
      old.points != points ||
      old.color != color ||
      old.shadows != shadows;
}
