import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_pace.dart';
import 'package:swiftie_quiz/domain/engine/snow/snowball.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/services/window/window_bounds.dart';
import 'package:swiftie_quiz/state/attention_controller.dart';
import 'package:swiftie_quiz/state/audio_controller.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/misu_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';
import 'package:swiftie_quiz/ui/kit/modal_stack.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_layers.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_target.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_touch.dart';
import 'package:swiftie_quiz/ui/seasonal/snowman_picture.dart';
import 'package:swiftie_quiz/ui/theme/app_layout.dart';
import 'package:swiftie_quiz/ui/theme/app_motion.dart';

enum SnowFigureSize {
  none,
  small,
  large;

  double get builtScale => switch (this) {
    SnowFigureSize.none => 0,
    SnowFigureSize.small => 0.5,
    SnowFigureSize.large => 1,
  };
}

enum _WordsNews { none, changed, missed }

class SeasonalHost extends ConsumerStatefulWidget {
  const SeasonalHost({
    super.key,
    required this.screen,
    this.above = const [],
    this.figures = SnowFigureSize.none,
    this.builds = SnowFigureSize.large,
    this.invites = false,
  });

  static const double fullFlakes = 150;
  static const double fewestFlakes = 90;
  static const double fullArea = 1024 * 800;
  static const double clipShare = 0.45;
  static const double longestStep = 0.05;
  static const double shakeTravel = 34;
  static const Duration shakeWindow = Duration(milliseconds: 1100);
  static const Duration shakeQuiet = Duration(milliseconds: 1600);
  static const int shakeTurns = 3;
  static const double shakeShed = 0.88;
  static const double shakeWobble = 60;
  static const double movedPlaysFor = 3;
  static const double pointerPlaysFor = 0.4;
  static const double nearSnow = 60;
  static const Duration wordsEvery = Duration(milliseconds: 500);
  static const double largeFigure = 145;
  static const double figureFromHeight = 800;
  static const double smallestFigureScale = 0.7;
  static const double largestFigureScale = 1.15;
  static const double smallestFigure = 60;
  static const double snowMisuPlace = 0.455;
  static const double figureGap = 12;
  static const double figureSearchStep = 4;

  final Widget screen;
  final List<Widget> above;
  final SnowFigureSize figures;
  final SnowFigureSize builds;
  final bool invites;

  @override
  ConsumerState<SeasonalHost> createState() => _SeasonalHostState();
}

class _SeasonalHostState extends ConsumerState<SeasonalHost> {
  final GlobalKey _frameKey = GlobalKey();
  final GlobalKey _screenKey = GlobalKey();
  final GlobalKey _aboveKey = GlobalKey();
  final PointerTrail _trail = PointerTrail();
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onStateChange: _lifecycleChanged,
  );

  SnowScene? _scene;
  FlakeAtlas? _atlas;
  FlakeBuffers? _buffers;
  Timer? _timer;
  Duration? _timerInterval;
  Duration _lastStep = Duration.zero;
  StreamSubscription<Rect>? _bounds;
  Rect? _lastBounds;
  bool _timings = false;
  bool _still = false;
  bool _stillPainted = false;
  AppLifecycleState _appState =
      WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;

  Season? _season;
  bool _reduced = false;
  bool _modalOpen = false;
  bool _audioPlaying = false;
  Attention _attention = const Attention();
  Size _size = Size.zero;

  Offset? _pointer;
  Duration? _pointerTime;
  bool _gripping = false;
  double _playingFor = 0;
  double _movedFor = 0;
  MouseCursor _cursor = MouseCursor.defer;
  bool _cursorQueued = false;
  _WordsNews _wordsNews = _WordsNews.changed;
  Duration _wordsRestUntil = Duration.zero;
  bool _wordsKnown = false;
  bool _awaitingFrame = false;
  bool _ticking = false;

  int _direction = 0;
  double _run = 0;
  List<Duration> _turns = const [];
  Duration _quietUntil = Duration.zero;

  bool _hintAsked = false;
  bool _sawSeasonOff = false;

  SnowScene? get scene => _scene;

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void didUpdateWidget(SeasonalHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scene?.builtScale = widget.builds.builtScale;
    if (!identical(oldWidget.screen, widget.screen) ||
        oldWidget.figures != widget.figures) {
      _considerWords(_WordsNews.changed);
      _queueCursor();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _stopTimer();
    _stopTimings();
    unawaited(_bounds?.cancel());
    _bounds = null;
    _scene?.dispose();
    _scene = null;
    _atlas?.dispose();
    _atlas = null;
    super.dispose();
  }

  Duration _now() => ref.read(uptimeProvider)();

  bool get _canPlay =>
      _scene != null && !_still && !_modalOpen && _attention.focused;

  bool get _awake =>
      _scene != null &&
      !_still &&
      !_modalOpen &&
      _attention.focused &&
      !_attention.away &&
      _appState == AppLifecycleState.resumed;

  bool get _seen =>
      _scene != null &&
      _attention.focused &&
      !_attention.away &&
      _appState == AppLifecycleState.resumed;

  bool get _playing =>
      _playingFor > 0 || _movedFor > 0 || _gripping || (_scene?.busy ?? false);

  void _lifecycleChanged(AppLifecycleState state) {
    _appState = state;
    if (state != AppLifecycleState.resumed) {
      _letGo();
    }
    _syncTimer();
  }

  void _ensureScene(Season season) {
    if (_scene != null) {
      return;
    }
    final scene = SnowScene(random: ref.read(randomProvider))
      ..strength = season.strength
      ..builtScale = widget.builds.builtScale
      ..onHit = _hit
      ..begin(gently: _sawSeasonOff && !_reduced);
    _sawSeasonOff = false;
    _scene = scene;
    _hintAsked = false;
    _lastBounds = null;
    _stillPainted = false;
    _wordsNews = _WordsNews.changed;
    _wordsKnown = false;
    _bounds = ref.read(windowBoundsProvider).listen(_windowMoved);
    _startTimings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_scene, scene)) {
        return;
      }
      _syncTimer();
      _learnWords();
    });
  }

  void _dropScene() {
    final scene = _scene;
    if (scene == null) {
      return;
    }
    _scene = null;
    _stopTimer();
    _stopTimings();
    unawaited(_bounds?.cancel());
    _bounds = null;
    _gripping = false;
    _pointer = null;
    _pointerTime = null;
    _cursor = MouseCursor.defer;
    _size = Size.zero;
    _still = false;
    _stillPainted = false;
    _playingFor = 0;
    _movedFor = 0;
    _ticking = false;
    _direction = 0;
    _run = 0;
    _turns = const [];
    _quietUntil = Duration.zero;
    WidgetsBinding.instance.addPostFrameCallback((_) => scene.dispose());
  }

  void _startTimings() {
    if (_timings) {
      return;
    }
    _timings = true;
    SchedulerBinding.instance.addTimingsCallback(_frameTimings);
  }

  void _stopTimings() {
    if (!_timings) {
      return;
    }
    _timings = false;
    SchedulerBinding.instance.removeTimingsCallback(_frameTimings);
  }

  void _frameTimings(List<FrameTiming> timings) {
    final scene = _scene;
    if (scene == null) {
      return;
    }
    final before = scene.pace.quality;
    for (final timing in timings) {
      scene.pace.frame(timing.buildDuration + timing.rasterDuration);
    }
    if (scene.pace.quality != before && mounted) {
      setState(() {});
    }
  }

  void _syncTimer() {
    final wasFalling = _timer != null;
    if (mounted && _awake) {
      _runTimer();
    } else {
      _stopTimer();
    }
    final stopped = wasFalling && _timer == null;
    _considerWords(stopped ? _WordsNews.changed : _WordsNews.none);
  }

  void _runTimer() {
    final interval = _scene!.pace.interval(playing: _playing);
    if (_timer != null && interval == _timerInterval) {
      return;
    }
    final wasRunning = _timer != null;
    _stopTimer();
    if (!wasRunning) {
      _lastStep = _now();
    }
    _timerInterval = interval;
    _timer = Timer.periodic(interval, (_) => _tick());
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _timerInterval = null;
  }

  void _considerWords(_WordsNews news) {
    if (_scene == null) {
      return;
    }
    if (!_seen) {
      _wordsNews = _WordsNews.missed;
      return;
    }
    if (news.index > _wordsNews.index) {
      _wordsNews = news;
    }
    final scheduler = SchedulerBinding.instance;
    switch (scheduler.schedulerPhase) {
      case SchedulerPhase.postFrameCallbacks:
        scheduleMicrotask(_catchUpWithWords);
      case SchedulerPhase.idle when !scheduler.hasScheduledFrame:
        _catchUpWithWords();
      case _:
        break;
    }
    if (_wordsDue || _timer == null) {
      _awaitFrame();
    }
  }

  bool get _wordsDue =>
      _wordsNews != _WordsNews.none ||
      (!_wordsKnown && _now() >= _wordsRestUntil);

  void _catchUpWithWords() {
    if (mounted && _seen && _wordsDue) {
      _learnWords();
    }
  }

  void _learnWords() {
    final scene = _scene;
    final frame = _frame;
    if (scene == null || frame == null || !frame.hasSize) {
      return;
    }
    final news = _wordsNews;
    _wordsNews = _WordsNews.none;
    if (!_wordsKnown) {
      _readWords(scene, frame, announced: news != _WordsNews.none);
    }
    _placeFigures(
      scene.words,
      atOnce: _still || !_awake || news == _WordsNews.missed,
    );
  }

  void _awaitFrame() {
    if (_awaitingFrame) {
      return;
    }
    _awaitingFrame = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _frameDrawn());
  }

  void _frameDrawn() {
    _awaitingFrame = false;
    _wordsKnown = false;
    if (!mounted) {
      return;
    }
    final wasTicking = _ticking;
    _ticking = SchedulerBinding.instance.transientCallbackCount > 0;
    _considerWords(
      wasTicking && !_ticking ? _WordsNews.changed : _WordsNews.none,
    );
  }

  void _tick() {
    final scene = _scene;
    if (scene == null || !mounted) {
      _stopTimer();
      return;
    }
    final now = _now();
    final seconds = min(
      SeasonalHost.longestStep,
      max(0.0, (now - _lastStep).inMicroseconds / 1e6),
    );
    _lastStep = now;
    final pointer = _pointer;
    if (_gripping && pointer != null) {
      scene.holdGrip(pointer, seconds);
    }
    scene.step(seconds);
    _playingFor = max(0, _playingFor - seconds);
    _movedFor = max(0, _movedFor - seconds);
    _syncTimer();
  }

  void _applyWanted() {
    final scene = _scene;
    final season = _season;
    if (scene == null || season == null || _size.isEmpty) {
      return;
    }
    final area = _size.width * _size.height / SeasonalHost.fullArea;
    final base = (SeasonalHost.fullFlakes * area).clamp(
      SeasonalHost.fewestFlakes,
      SeasonalHost.fullFlakes,
    );
    final wanted =
        base *
        scene.pace.share *
        (_audioPlaying ? SeasonalHost.clipShare : 1) *
        season.strength;
    scene.wanted = wanted;
  }

  void _enterStill() {
    final scene = _scene;
    if (scene == null || _stillPainted || _size.isEmpty) {
      return;
    }
    _stillPainted = true;
    _letGo();
    scene.flakes.scatter();
    scene.startShare = SnowScene.stillShare;
    scene.fillAll(SnowScene.stillShare);
    _placeFigures(scene.words, atOnce: true);
  }

  void _resized(Size size) {
    final scene = _scene;
    if (scene == null || size == _size) {
      return;
    }
    final first = _size.isEmpty;
    _size = size;
    scene.resize(size);
    if (first) {
      _applyWanted();
    }
    _considerWords(_WordsNews.changed);
  }

  void _windowMoved(Rect next) {
    final scene = _scene;
    final previous = _lastBounds;
    _lastBounds = next;
    if (scene == null || previous == null || !_awake) {
      return;
    }
    if (next.size != previous.size) {
      return;
    }
    final move = next.topLeft - previous.topLeft;
    if (move == Offset.zero) {
      return;
    }
    scene
      ..carry(move)
      ..nudgeFigures(-move.dx * 0.1);
    _movedFor = SeasonalHost.movedPlaysFor;
    _noticeTurn(move.dx);
    _syncTimer();
  }

  void _noticeTurn(double dx) {
    final direction = dx.sign.toInt();
    if (direction == 0) {
      return;
    }
    final now = _now();
    if (direction == _direction) {
      _run += dx.abs();
    } else {
      if (_direction != 0 && _run > SeasonalHost.shakeTravel) {
        _turns = [
          for (final turn in _turns)
            if (now - turn <= SeasonalHost.shakeWindow) turn,
          now,
        ];
      }
      _direction = direction;
      _run = dx.abs();
    }
    if (_turns.length >= SeasonalHost.shakeTurns && now >= _quietUntil) {
      _turns = const [];
      _quietUntil = now + SeasonalHost.shakeQuiet;
      _scene
        ?..shake(SeasonalHost.shakeShed)
        ..nudgeFigures(SeasonalHost.shakeWobble * direction);
    }
  }

  Iterable<RenderBox> get _layers => [
    for (final key in [_aboveKey, _screenKey])
      if (key.currentContext?.findRenderObject() case final RenderBox box) box,
  ];

  RenderBox? get _frame =>
      _frameKey.currentContext?.findRenderObject() as RenderBox?;

  void _readWords(SnowScene scene, RenderBox frame, {required bool announced}) {
    _wordsKnown = true;
    _awaitFrame();
    final now = _now();
    final nextFrameMayBeLast = announced && _timer == null;
    final rested =
        nextFrameMayBeLast || now - _wordsRestUntil >= SeasonalHost.wordsEvery;
    _wordsRestUntil = rested ? now : now + SeasonalHost.wordsEvery;
    scene.origin = frame;
    scene.words = [
      for (final layer in _layers) ...wordsAndControls(layer, frame),
    ];
    scene.text = [for (final layer in _layers) ...wordsOf(layer, frame)];
  }

  double get _figureHeight {
    final scale = (_size.height / SeasonalHost.figureFromHeight).clamp(
      SeasonalHost.smallestFigureScale,
      SeasonalHost.largestFigureScale,
    );
    final narrow = AppLayout.forWidth(_size.width).isNarrow;
    final large = SeasonalHost.largeFigure * scale * (narrow ? 0.5 : 1);
    final height = switch (widget.figures) {
      SnowFigureSize.large => large,
      SnowFigureSize.small => large / 2,
      SnowFigureSize.none => 0.0,
    };
    return max(SeasonalHost.smallestFigure, height);
  }

  void _placeFigures(List<Rect> blocked, {required bool atOnce}) {
    final scene = _scene;
    if (scene == null) {
      return;
    }
    if (widget.figures == SnowFigureSize.none || _size.isEmpty) {
      scene.removeFigures();
      return;
    }
    final height = _figureHeight;
    final taken = <Rect>[];
    for (final (kind, share) in const [
      (SnowFigureKind.snowMisu, SeasonalHost.snowMisuPlace),
    ]) {
      final size = SnowFigurePicture.sizeOf(kind, height);
      final place = _freePlace(size, _size.width * share, [
        ...blocked,
        for (final rect in taken) rect.inflate(SeasonalHost.figureGap),
      ]);
      if (place != null) {
        taken.add(place);
      }
      scene.placeFigure(kind, place, now: atOnce);
    }
  }

  Rect? _freePlace(Size size, double preferred, List<Rect> blocked) {
    final left = size.width / 2;
    final right = _size.width - size.width / 2;
    if (right < left) {
      return null;
    }
    final start = preferred.clamp(left, right);
    final reach = max(start - left, right - start);
    for (
      var offset = 0.0;
      offset <= reach;
      offset += SeasonalHost.figureSearchStep
    ) {
      for (final x
          in offset == 0 ? [start] : [start - offset, start + offset]) {
        if (x < left || x > right) {
          continue;
        }
        final box = Rect.fromLTWH(
          x - size.width / 2,
          _size.height - size.height,
          size.width,
          size.height,
        );
        if (!blocked.any((rect) => rect.overlaps(box))) {
          return box;
        }
      }
    }
    return null;
  }

  void _queueCursor() {
    if (_cursorQueued) {
      return;
    }
    _cursorQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cursorQueued = false;
      if (mounted) {
        _updateCursor();
      }
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  SnowSpot _spotAt(Offset local) {
    final frame = _frame;
    if (frame == null || !frame.attached) {
      return SnowSpot.control;
    }
    return spotAt(_layers, frame.localToGlobal(local));
  }

  void _updateCursor() {
    final pointer = _pointer;
    final next =
        pointer != null && _canPlay && _spotAt(pointer) == SnowSpot.open
        ? SystemMouseCursors.grab
        : MouseCursor.defer;
    if (next != _cursor) {
      setState(() => _cursor = next);
    }
  }

  bool _nearSnow(Offset at) {
    final scene = _scene;
    if (scene == null) {
      return false;
    }
    if (at.dy >
        _size.height - SnowScene.groundCap * 1.25 - SeasonalHost.nearSnow) {
      return true;
    }
    for (final edge in scene.ledges) {
      if (scene
          .sceneRectOf(edge.box)
          .inflate(SeasonalHost.nearSnow)
          .contains(at)) {
        return true;
      }
    }
    return false;
  }

  void _pointerMoved(PointerEvent event) {
    final scene = _scene;
    final at = event.localPosition;
    final from = _pointer;
    final fromTime = _pointerTime;
    _pointer = at;
    _pointerTime = event.timeStamp;
    if (scene == null) {
      return;
    }
    _trail.add(event.timeStamp, at);
    if (_canPlay || _cursor != MouseCursor.defer) {
      _queueCursor();
    }
    if (_still || from == null || fromTime == null) {
      return;
    }
    final seconds = ((event.timeStamp - fromTime).inMicroseconds / 1e6).clamp(
      1 / 240,
      0.1,
    );
    if (_nearSnow(at) || _nearSnow(from)) {
      scene.brush(from: from, to: at, seconds: seconds);
      _playingFor = SeasonalHost.pointerPlaysFor;
    }
    if (_gripping) {
      _playingFor = SeasonalHost.pointerPlaysFor;
    }
    _syncTimer();
  }

  void _pointerDown(PointerDownEvent event) {
    final scene = _scene;
    _pointer = event.localPosition;
    _pointerTime = event.timeStamp;
    if (scene == null ||
        !_canPlay ||
        event.kind != PointerDeviceKind.mouse ||
        event.buttons != kPrimaryButton ||
        !_grips(scene, event.localPosition)) {
      return;
    }
    _trail
      ..clear()
      ..add(event.timeStamp, event.localPosition);
    _gripping = true;
    scene.startGrip(event.localPosition);
    _syncTimer();
  }

  bool _grips(SnowScene scene, Offset at) => switch (_spotAt(at)) {
    SnowSpot.open => true,
    SnowSpot.words => scene.looseSnowballAt(at),
    SnowSpot.control => false,
  };

  void _pointerUp(PointerUpEvent event) {
    final scene = _scene;
    if (!_gripping || scene == null) {
      return;
    }
    _gripping = false;
    _trail.add(event.timeStamp, event.localPosition);
    scene.releaseGrip(
      at: event.localPosition,
      velocity: _trail.velocity(),
      peak: _trail.peak(),
      targets: scene.activeTargets(),
    );
    _trail.clear();
    _syncTimer();
  }

  void _letGo() {
    if (!_gripping) {
      return;
    }
    _gripping = false;
    _trail.clear();
    _scene?.dropGrip();
  }

  void _pointerLeft() {
    _letGo();
    _pointer = null;
    _pointerTime = null;
    if (_cursor != MouseCursor.defer) {
      setState(() => _cursor = MouseCursor.defer);
    }
  }

  void _hit(SnowTargetKind kind, Snowball ball) {
    final misu = ref.read(misuControllerProvider.notifier);
    switch (kind) {
      case SnowTargetKind.misu:
        misu.snowballHit();
      case SnowTargetKind.snowMisu:
        misu.snowMisuHit();
    }
  }

  void _invite() {
    if (!widget.invites) {
      _hintAsked = false;
      return;
    }
    if (_hintAsked || !_awake) {
      return;
    }
    _hintAsked = true;
    ref.read(misuControllerProvider.notifier).snowballHint();
  }

  void _misuThrew(int? before, int thrown) {
    final scene = _scene;
    if (scene == null || _still || thrown <= (before ?? 0)) {
      return;
    }
    final misu = [
      for (final spot in scene.targets)
        if (spot.kind == SnowTargetKind.misu) spot.box,
    ].where((box) => !box.isEmpty).firstOrNull;
    if (misu == null) {
      return;
    }
    scene.misuThrow(
      from: scene.sceneRectOf(misu).center,
      to: scene.nextThrowSpot(_size),
    );
    _syncTimer();
  }

  void _questionOpened(bool? before, bool open) {
    if (open && before != true) {
      _scene?.clearMisuSnow();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(misuControllerProvider.select((misu) => misu.thrown), _misuThrew)
      ..listen(
        gameControllerProvider.select((game) => game.questionOpen),
        _questionOpened,
      );
    final season = ref.watch(seasonProvider);
    final calendarSeason = ref.watch(calendarSeasonProvider);
    final attention = ref.watch(
      attentionProvider.select(
        (seen) => Attention(focused: seen.focused, away: seen.away),
      ),
    );
    final modalOpen = ref.watch(
      modalStackProvider.select((modals) => modals.isNotEmpty),
    );
    final audioPlaying = ref.watch(
      audioControllerProvider.select((audio) => audio.playing),
    );
    final era = tonightsEra(ref.watch(clockProvider)());
    final reduced = AppMotion.reduced(context);
    final brightness = Theme.of(context).brightness;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);

    _attention = attention;
    _reduced = reduced;
    if (modalOpen && !_modalOpen) {
      _letGo();
    }
    if (!attention.focused) {
      _letGo();
    }
    _modalOpen = modalOpen;
    _audioPlaying = audioPlaying;
    _season = season;
    if (season == null && calendarSeason != null) {
      _sawSeasonOff = true;
    }
    if (season == null) {
      _dropScene();
    } else {
      _ensureScene(season);
    }
    final scene = _scene;
    SnowPalette? palette;
    if (scene != null && season != null) {
      scene
        ..strength = season.strength
        ..era = Color(era.placeholderArgb);
      final still = _reduced || scene.pace.quality == SnowQuality.still;
      if (still != _still) {
        _still = still;
        _stillPainted = false;
      }
      palette = SnowPalette.of(brightness, scene.era);
      final atlas = _atlas;
      if (atlas == null || !atlas.suits(palette, pixelRatio)) {
        _atlas = FlakeAtlas.build(palette, pixelRatio);
        if (atlas != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => atlas.dispose());
        }
      }
      _buffers ??= FlakeBuffers(scene.flakes.x.length);
      _applyWanted();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(_scene, scene)) {
          return;
        }
        if (_still) {
          _enterStill();
        }
        _syncTimer();
        _invite();
      });
    } else {
      _still = false;
    }
    final atlas = _atlas;
    final buffers = _buffers;
    final look = palette;
    final eraKey = era.key;

    Widget layer(CustomPainter? painter) => IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(painter: painter, size: Size.infinite),
        ),
      ),
    );

    final showing =
        scene != null && look != null && atlas != null && buffers != null;
    return SeasonalScope(
      scene: scene,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerHover: _pointerMoved,
        onPointerMove: _pointerMoved,
        onPointerDown: _pointerDown,
        onPointerUp: _pointerUp,
        onPointerCancel: (_) => _letGo(),
        child: MouseRegion(
          opaque: false,
          hitTestBehavior: HitTestBehavior.translucent,
          cursor: _cursor,
          onExit: (_) => _pointerLeft(),
          child: LayoutBuilder(
            builder: (context, constraints) {
              _resized(constraints.biggest);
              return Stack(
                key: _frameKey,
                fit: StackFit.expand,
                children: [
                  layer(
                    showing
                        ? BackSnowPainter(
                            scene: scene,
                            atlas: atlas,
                            buffers: buffers,
                            palette: look,
                          )
                        : null,
                  ),
                  layer(
                    showing
                        ? GroundSnowPainter(scene: scene, palette: look)
                        : null,
                  ),
                  IgnorePointer(
                    child: ExcludeSemantics(
                      child: showing
                          ? _FigureLayer(
                              scene: scene,
                              eraKey: eraKey,
                              height: () => _figureHeight,
                              strength: season?.strength ?? 1,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  IgnorePointer(
                    child: ExcludeSemantics(
                      child: showing && widget.builds != SnowFigureSize.none
                          ? _BuiltLayer(
                              scene: scene,
                              eraKey: eraKey,
                              scale: widget.builds.builtScale,
                              strength: season?.strength ?? 1,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                  NotificationListener<ScrollNotification>(
                    onNotification: (_) {
                      _considerWords(_WordsNews.changed);
                      return false;
                    },
                    child: KeyedSubtree(key: _screenKey, child: widget.screen),
                  ),
                  layer(
                    showing && !modalOpen
                        ? FrontSnowPainter(
                            scene: scene,
                            atlas: atlas,
                            buffers: buffers,
                            palette: look,
                          )
                        : null,
                  ),
                  Stack(
                    key: _aboveKey,
                    fit: StackFit.expand,
                    children: widget.above,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FigureLayer extends StatelessWidget {
  const _FigureLayer({
    required this.scene,
    required this.eraKey,
    required this.height,
    required this.strength,
  });

  final SnowScene scene;
  final String eraKey;
  final double Function() height;
  final double strength;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: scene.figuresChanged,
    builder: (context, _) => Stack(
      fit: StackFit.expand,
      children: [
        for (final standing in scene.figures)
          Positioned.fromRect(
            key: ValueKey(standing.kind),
            rect: standing.box,
            child: Opacity(
              opacity: standing.shown.clamp(0.0, 1.0),
              child: SnowTargetBox(
                kind: switch (standing.kind) {
                  SnowFigureKind.snowMisu => SnowTargetKind.snowMisu,
                },
                active:
                    standing.shown > 0.5 &&
                    standing.figure.risen > 0.5 &&
                    !standing.figure.fallen,
                child: OverflowBox(
                  alignment: Alignment.bottomCenter,
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: SnowFigurePicture(
                    kind: standing.kind,
                    eraKey: eraKey,
                    figure: standing.figure,
                    height: height(),
                    strength: strength,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _BuiltLayer extends StatelessWidget {
  const _BuiltLayer({
    required this.scene,
    required this.eraKey,
    required this.scale,
    required this.strength,
  });

  final SnowScene scene;
  final String eraKey;
  final double scale;
  final double strength;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: scene.yardChanged,
    builder: (context, _) => scene.yard.piles.isEmpty
        ? const SizedBox.shrink()
        : ClipPath(
            clipper: ClearOfWordsClipper(scene),
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final pile in scene.yard.piles)
                  () {
                    final size = SnowmanPicture.sizeOf(pile, scale);
                    return Positioned(
                      key: ValueKey(pile.id),
                      left: pile.x - size.width / 2,
                      top: scene.restLineAt(pile.x) - size.height,
                      width: size.width,
                      height: size.height,
                      child: SnowmanPicture(
                        pile: pile,
                        eraKey: eraKey,
                        scale: scale,
                        strength: strength,
                      ),
                    );
                  }(),
              ],
            ),
          ),
  );
}
