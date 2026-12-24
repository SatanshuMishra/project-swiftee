import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/app/attention_listener.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_bank.dart';
import 'package:swiftie_quiz/services/window/window_bounds.dart';
import 'package:swiftie_quiz/state/attention_controller.dart';
import 'package:swiftie_quiz/state/audio_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';
import 'package:swiftie_quiz/ui/kit/swiftie_modal.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_host.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_ledge.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _window = Key('window');
const _screen = Key('screen');
const _backdrop = Color(0xFF4A4A4A);
const _winter = Season(event: SeasonalEvent.winter, strength: 1);
const _tick = Duration(milliseconds: 33);
const _snowCode = 'package:swiftie_quiz/ui/seasonal/';

typedef _Picture = ({Uint8List pixels, int width});

final class _SnowTimers {
  final List<({Timer timer, String origin})> _made = [];
  int _snowFired = 0;

  Iterable<Timer> get running => _made
      .where((made) => made.timer.isActive && made.origin.contains(_snowCode))
      .map((made) => made.timer);

  int get fired => _snowFired;

  Future<void> watch(Future<void> Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, callback) {
        final origin = StackTrace.current.toString();
        return _keep(
          parent.createTimer(zone, duration, () {
            _count(origin);
            callback();
          }),
          origin,
        );
      },
      createPeriodicTimer: (self, parent, zone, period, callback) {
        final origin = StackTrace.current.toString();
        return _keep(
          parent.createPeriodicTimer(zone, period, (timer) {
            _count(origin);
            callback(timer);
          }),
          origin,
        );
      },
    ),
  );

  void _count(String origin) {
    if (origin.contains(_snowCode)) {
      _snowFired++;
    }
  }

  Timer _keep(Timer timer, String origin) {
    _made.add((timer: timer, origin: origin));
    return timer;
  }
}

final class _Weather extends SeasonController {
  _Weather(this._start);

  final Season? _start;

  @override
  Season? build() => _start;

  void set(Season? season) => state = season;
}

void _sizeWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

ProviderContainer _container({
  Season? season = _winter,
  int seed = 7,
  List<Override> extra = const [],
}) {
  final container = ProviderContainer.test(
    overrides: [
      seasonProvider.overrideWith(() => _Weather(season)),
      randomProvider.overrideWithValue(Random(seed)),
      ...extra,
    ],
  );
  return container;
}

void _setSeason(ProviderContainer container, Season? season) =>
    (container.read(seasonProvider.notifier) as _Weather).set(season);

Widget _app(
  ProviderContainer container,
  Widget screen, {
  List<Widget> above = const [],
  SnowFigureSize figures = SnowFigureSize.none,
  bool invites = false,
  ThemeData? theme,
  double textScale = 1,
  bool host = true,
}) {
  final content = KeyedSubtree(key: _screen, child: screen);
  return UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: theme ?? AppTheme.dark,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: RepaintBoundary(
        key: _window,
        child: Material(
          color: _backdrop,
          animationDuration: Duration.zero,
          child: host
              ? SeasonalHost(
                  screen: content,
                  above: above,
                  figures: figures,
                  invites: invites,
                )
              : Stack(fit: StackFit.expand, children: [content, ...above]),
        ),
      ),
    ),
  );
}

SnowScene? _sceneOf(WidgetTester tester) =>
    SeasonalScope.of(tester.element(find.byKey(_screen)));

final _slowFrame = ui.FrameTiming(
  vsyncStart: 0,
  buildStart: 0,
  buildFinish: 10000,
  rasterStart: 10000,
  rasterFinish: 20000,
  rasterFinishWallTime: 20000,
);

Future<void> _snowFor(WidgetTester tester, Duration length) async {
  final end = length.inMicroseconds;
  for (var spent = 0; spent < end; spent += 100000) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<_Picture> _picture(WidgetTester tester) async {
  final element = tester.element(find.byKey(_window));
  final result = await tester.runAsync(() async {
    final image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    image.dispose();
    return (pixels: data!.buffer.asUint8List(), width: width);
  });
  return result!;
}

int _argbAt(_Picture picture, int x, int y) {
  final i = (y * picture.width + x) * 4;
  final p = picture.pixels;
  return 0xFF000000 | (p[i] << 16) | (p[i + 1] << 8) | p[i + 2];
}

bool _near(int argb, Color color, {int within = 4}) {
  final c = color.toARGB32();
  for (final shift in const [16, 8, 0]) {
    if ((((argb >> shift) & 0xFF) - ((c >> shift) & 0xFF)).abs() > within) {
      return false;
    }
  }
  return true;
}

bool _nearFlake(SnowScene scene, Offset spot) {
  final xs = scene.flakes.x;
  final ys = scene.flakes.y;
  final radii = scene.flakes.radius;
  for (var i = 0; i < xs.length; i++) {
    final reach = radii[i] * 2.9 + 2;
    if ((xs[i] - spot.dx).abs() <= reach && (ys[i] - spot.dy).abs() <= reach) {
      return true;
    }
  }
  return false;
}

Future<List<Offset>> _landings(
  WidgetTester tester,
  SnowScene scene,
  Duration length,
) async {
  final landed = <Offset>[];
  final count = scene.naturalCount;
  var xs = Float32List.fromList(scene.flakes.x.sublist(0, count));
  var ys = Float32List.fromList(scene.flakes.y.sublist(0, count));
  final end = length.inMicroseconds;
  for (var spent = 0; spent < end; spent += _tick.inMicroseconds) {
    final before = scene.steps;
    await tester.pump(_tick);
    final nextXs = Float32List.fromList(scene.flakes.x.sublist(0, count));
    final nextYs = Float32List.fromList(scene.flakes.y.sublist(0, count));
    if (scene.steps == before + 1) {
      for (var i = 0; i < count; i++) {
        if (nextYs[i] < ys[i] - 60) {
          landed.add(Offset(xs[i], ys[i]));
        }
      }
    }
    xs = nextXs;
    ys = nextYs;
  }
  return landed;
}

bool _onGround(SnowScene scene, Offset spot) =>
    spot.dy >= scene.size.height - SnowScene.groundCap * 1.25 - 8;

bool _onBox(Rect box, Offset spot, {double cap = 9}) =>
    spot.dx >= box.left - 2 &&
    spot.dx <= box.right + 2 &&
    spot.dy >= box.top - cap * 1.25 - 8 &&
    spot.dy <= box.top + 8;

class _TwoLedges extends StatelessWidget {
  const _TwoLedges();

  static const first = Rect.fromLTWH(120, 220, 260, 70);
  static const second = Rect.fromLTWH(600, 330, 240, 70);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      for (final rect in const [first, second])
        Positioned.fromRect(
          rect: rect,
          child: const SnowLedge(
            shape: SnowShape.flat,
            cap: 9,
            child: ColoredBox(color: Color(0xFF2E3A59)),
          ),
        ),
    ],
  );
}

class _OneLedge extends StatelessWidget {
  const _OneLedge();

  static const rect = Rect.fromLTWH(300, 520, 360, 60);
  static const ledgeKey = Key('one ledge');

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fromRect(
        rect: rect,
        child: const SnowLedge(
          key: ledgeKey,
          shape: SnowShape.flat,
          cap: 9,
          child: ColoredBox(color: Color(0xFF2E3A59)),
        ),
      ),
    ],
  );
}

class _Scrolling extends StatelessWidget {
  const _Scrolling({required this.controller, required this.left});

  static const boxKey = Key('scrolling box');
  static const top = 300.0;

  final ScrollController controller;
  final double left;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width * 0.4;
    return Stack(
      children: [
        AnimatedPositioned(
          duration: const Duration(milliseconds: 300),
          left: left,
          top: 40,
          width: width,
          height: 520,
          child: SingleChildScrollView(
            controller: controller,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: top),
                SnowLedge(
                  shape: SnowShape.flat,
                  cap: 9,
                  child: Container(
                    key: boxKey,
                    padding: const EdgeInsets.all(12),
                    color: const Color(0xFF2E3A59),
                    child: const Text('Placeholder words'),
                  ),
                ),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

Future<void> _expectSnowOnTheBox(
  WidgetTester tester, {
  required Color cap,
  required Color otherCap,
  required String after,
}) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  final scene = _sceneOf(tester)!;
  final box = tester.getRect(find.byKey(_Scrolling.boxKey));
  final edge = scene.ledges.single;
  expect((edge.box.top - box.top).abs(), lessThanOrEqualTo(1), reason: after);
  expect((edge.box.left - box.left).abs(), lessThanOrEqualTo(1), reason: after);
  expect(
    (edge.box.right - box.right).abs(),
    lessThanOrEqualTo(1),
    reason: after,
  );
  final bank = edge.bank;
  expect(bank.width, closeTo(box.width - 2 * edge.inset, 1), reason: after);
  double lowestNear(double x) {
    var lowest = double.infinity;
    for (var dx = -6.0; dx <= 6; dx += 1) {
      final at = x + dx - box.left - edge.inset;
      lowest = min(lowest, at < 0 || at > bank.width ? 0 : bank.depthAt(at));
    }
    return lowest;
  }

  final thirds = [
    for (final share in const [1 / 6, 1 / 2, 5 / 6])
      [
        for (var dx = -box.width / 6; dx < box.width / 6; dx += 2)
          bank.depthAt(
            (bank.width * share + dx).clamp(0, bank.width).toDouble(),
          ),
      ].reduce(max),
  ];
  expect(
    thirds.every((deepest) => deepest >= 1.5),
    isTrue,
    reason: 'snow does not reach across the box $after: $thirds',
  );
  final picture = await _picture(tester);
  final top = box.top.round();
  final bare = <int>[];
  var themed = 0;
  var otherThemed = 0;
  for (var x = (box.left + 8).ceil(); x < box.right - 8; x++) {
    var snowy = false;
    for (var y = top - 12; y < top; y++) {
      final argb = _argbAt(picture, x, y);
      snowy = snowy || !_near(argb, _backdrop, within: 30);
      if (_near(argb, cap, within: 6)) {
        themed++;
      }
      if (_near(argb, otherCap, within: 6)) {
        otherThemed++;
      }
    }
    if (!snowy && lowestNear(x + 0.5) >= 1.5) {
      bare.add(x);
    }
  }
  expect(bare, isEmpty, reason: 'no snow on the box top at $bare $after');
  expect(themed, greaterThan(20), reason: 'snow not in the theme $after');
  expect(otherThemed, 0, reason: 'snow in the other theme $after');
  final landed = await _landings(tester, scene, const Duration(seconds: 6));
  final rect = tester.getRect(find.byKey(_Scrolling.boxKey));
  expect(
    landed.where((spot) => _onBox(rect, spot)),
    isNotEmpty,
    reason: 'no flake landed on the box $after',
  );
}

class _Shown extends StatelessWidget {
  const _Shown(this.screen);

  final ValueNotifier<Widget> screen;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Widget>(
    valueListenable: screen,
    builder: (context, shown, _) => shown,
  );
}

class _Places extends StatelessWidget {
  const _Places({this.dialog = false});

  static const empty = Offset(820, 140);
  static const words = Rect.fromLTWH(100, 100, 220, 30);
  static const button = Offset(160, 220);
  static const field = Rect.fromLTWH(100, 300, 240, 56);
  static const ledge = Rect.fromLTWH(520, 420, 240, 60);
  static const question = Key('question');

  final bool dialog;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fromRect(rect: words, child: const Text('Placeholder words')),
      Positioned(
        left: button.dx - 60,
        top: button.dy - 20,
        width: 120,
        height: 40,
        child: ElevatedButton(
          style: const ButtonStyle(
            mouseCursor: WidgetStatePropertyAll(SystemMouseCursors.click),
          ),
          onPressed: () {},
          child: const Text('Press'),
        ),
      ),
      Positioned.fromRect(rect: field, child: const TextField()),
      Positioned.fromRect(
        rect: ledge,
        child: const SnowLedge(
          shape: SnowShape.flat,
          cap: 9,
          child: ColoredBox(color: Color(0xFF2E3A59)),
        ),
      ),
      if (dialog)
        const SwiftieModal(
          child: SizedBox(
            key: question,
            width: 300,
            height: 120,
            child: Text('Placeholder question'),
          ),
        ),
    ],
  );
}

class _LongPage extends StatelessWidget {
  const _LongPage();

  static const empty = Offset(820, 400);
  static const words = Rect.fromLTWH(100, 100, 220, 30);
  static const button = Offset(160, 220);
  static const scrollbar = Offset(1020, 60);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: EdgeInsets.only(left: words.left, top: words.top, bottom: 1200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.fromSize(
            size: words.size,
            child: const Text('Placeholder words'),
          ),
          SizedBox(height: button.dy - words.bottom - 20),
          SizedBox(
            width: 120,
            height: 40,
            child: ElevatedButton(onPressed: () {}, child: const Text('Press')),
          ),
        ],
      ),
    ),
  );
}

final class _Clip extends AudioController {
  @override
  AudioState build() => AudioState.idle;

  void sound({required bool playing}) =>
      state = state.copyWith(playing: playing);
}

MouseCursor? get _cursor =>
    RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

Future<bool> _gathersAt(
  WidgetTester tester,
  TestGesture mouse,
  Offset at,
) async {
  final scene = _sceneOf(tester)!;
  await mouse.moveTo(at);
  await tester.pump();
  await mouse.down(at);
  for (var held = 0; held < 19; held++) {
    await tester.pump(_tick);
  }
  final gathered = scene.grip?.gathering ?? false;
  await mouse.up();
  await tester.pump();
  return gathered;
}

class _Busy extends StatelessWidget {
  const _Busy({this.bottomLine = false});

  final bool bottomLine;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned(left: 40, top: 40, child: Text('Placeholder title')),
      Positioned(
        left: 40,
        bottom: 30,
        child: ElevatedButton(onPressed: () {}, child: const Text('Back')),
      ),
      const Positioned(right: 40, bottom: 50, child: Text('Placeholder words')),
      Center(
        child: ElevatedButton(onPressed: () {}, child: const Text('Start')),
      ),
      if (bottomLine)
        Positioned(
          left: 0,
          right: 0,
          bottom: 6,
          child: Text('Placeholder words ' * 60),
        ),
    ],
  );
}

const _frame = Duration(milliseconds: 16);
const _walksPerRead = 2;
const _readsInOneSecond = 3;
const _readsInThreeSeconds = 7;
const _readsInFourSecondsAndBack = 9;

Future<void> _framesFor(WidgetTester tester, Duration length) async {
  for (var spent = Duration.zero; spent < length; spent += _frame) {
    await tester.pump(_frame);
  }
}

final class _Walks {
  int count = 0;
}

class _CountedWalks extends SingleChildRenderObjectWidget {
  const _CountedWalks({required this.walks, super.child});

  final _Walks walks;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCountedWalks(walks);
}

class _RenderCountedWalks extends RenderProxyBox {
  _RenderCountedWalks(this.walks);

  final _Walks walks;

  @override
  void visitChildren(RenderObjectVisitor visitor) {
    walks.count++;
    super.visitChildren(visitor);
  }
}

class _SpinningRecord extends StatefulWidget {
  const _SpinningRecord({
    required this.spinning,
    required this.progress,
    required this.walks,
  });

  static const playing = 'Name the song before the record stops.';
  static const after = 'The record stopped. Pick your answer.';

  final ValueNotifier<bool> spinning;
  final ValueNotifier<double> progress;
  final _Walks walks;

  @override
  State<_SpinningRecord> createState() => _SpinningRecordState();
}

class _SpinningRecordState extends State<_SpinningRecord>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  @override
  void initState() {
    super.initState();
    widget.spinning.addListener(_spinningChanged);
  }

  @override
  void dispose() {
    widget.spinning.removeListener(_spinningChanged);
    _spin.dispose();
    super.dispose();
  }

  void _spinningChanged() {
    if (!widget.spinning.value) {
      _spin.stop();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => _CountedWalks(
    walks: widget.walks,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RotationTransition(
            turns: _spin,
            child: const SizedBox.square(
              dimension: 120,
              child: ColoredBox(color: Color(0xFF202020)),
            ),
          ),
          Text(
            widget.spinning.value
                ? _SpinningRecord.playing
                : _SpinningRecord.after,
          ),
          SizedBox(
            width: 300,
            height: 6,
            child: ValueListenableBuilder<double>(
              valueListenable: widget.progress,
              builder: (context, played, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: played,
                child: const ColoredBox(color: Color(0xFF808080)),
              ),
            ),
          ),
          for (final answer in const ['Willow', 'Cardigan', 'Exile', 'Seven'])
            ElevatedButton(onPressed: () {}, child: Text(answer)),
        ],
      ),
    ),
  );
}

class _WordsOnTheGround extends StatelessWidget {
  const _WordsOnTheGround();

  static const words = 'Stick to the albums you love most.';

  @override
  Widget build(BuildContext context) => const Stack(
    children: [Positioned(left: 40, bottom: 8, child: Text(words))],
  );
}

class _FieldOnTheGround extends StatelessWidget {
  const _FieldOnTheGround();

  static const field = Rect.fromLTWH(40, 535, 600, 28);
  static const title = 'Title';
  static const titleBox = Rect.fromLTWH(40, 505, 600, 28);

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fromRect(
        rect: titleBox,
        child: const Text(title, style: TextStyle(fontSize: 14)),
      ),
      Positioned.fromRect(
        rect: field,
        child: const TextField(
          decoration: InputDecoration.collapsed(hintText: ''),
        ),
      ),
    ],
  );
}

bool _sameColour(int a, int b, {int within = 6}) {
  for (final shift in const [16, 8, 0]) {
    if ((((a >> shift) & 0xFF) - ((b >> shift) & 0xFF)).abs() > within) {
      return false;
    }
  }
  return true;
}

List<Rect> _wordsAndButtons(WidgetTester tester) => [
  for (final element in find.byType(RichText).evaluate())
    tester.getRect(find.byWidget(element.widget)),
  for (final element in find.byType(ElevatedButton).evaluate())
    tester.getRect(find.byWidget(element.widget)),
];

List<StandingFigure> _standing(SnowScene scene) => [
  for (final figure in scene.figures)
    if (figure.shown > 0) figure,
];

void _expectClear(WidgetTester tester, SnowScene scene, String where) {
  final blocked = _wordsAndButtons(tester);
  for (final figure in _standing(scene)) {
    expect(
      (figure.box.bottom - scene.size.height).abs(),
      lessThanOrEqualTo(1),
      reason: '${figure.kind} is off the ground $where',
    );
    for (final rect in blocked) {
      expect(
        figure.box.overlaps(rect),
        isFalse,
        reason: '${figure.kind} at ${figure.box} touches $rect $where',
      );
    }
  }
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$_count'),
        ElevatedButton(
          onPressed: () => setState(() => _count++),
          child: const Text('Add'),
        ),
      ],
    ),
  );
}

Future<void> _quietFor(WidgetTester tester, Duration length) async {
  final end = length.inSeconds;
  for (var spent = 0; spent < end; spent += 10) {
    await tester.pump(Duration(seconds: min(10, end - spent)));
  }
}

List<String> _snowWaitingToDraw(WidgetTester tester) {
  final waiting = <String>[];
  void visit(Element element) {
    final render = element.renderObject;
    if (element.dirty) {
      waiting.add('${element.widget.runtimeType} needs a build');
    } else if (render != null && element is RenderObjectElement) {
      if (render.debugNeedsLayout) {
        waiting.add('${element.widget.runtimeType} needs a layout');
      } else if (render.debugNeedsPaint) {
        waiting.add('${element.widget.runtimeType} needs a paint');
      }
    }
    element.visitChildren(visit);
  }

  visit(tester.element(find.byType(SeasonalHost)));
  return waiting;
}

Future<void> _expectNoSnowWork(
  WidgetTester tester,
  _SnowTimers timers,
  Duration length,
  String during,
) async {
  expect(
    _snowWaitingToDraw(tester),
    isEmpty,
    reason: 'the snow already asked for a frame $during',
  );
  _expectNoFrameScheduled(tester, 'as $during began');
  final fired = timers.fired;
  await tester.binding.delayed(length);
  expect(timers.fired, fired, reason: 'a snow timer fired $during');
  expect(timers.running, isEmpty, reason: 'a snow timer is running $during');
  expect(
    _snowWaitingToDraw(tester),
    isEmpty,
    reason: 'the snow asked for a frame $during',
  );
  await tester.pump();
  _expectNoFrameScheduled(tester, 'after a frame $during');
}

void _expectNoFrameScheduled(WidgetTester tester, String during) {
  expect(
    tester.binding.hasScheduledFrame,
    isFalse,
    reason: 'a frame is scheduled $during',
  );
}

Future<void> _expectStill(
  WidgetTester tester,
  _SnowTimers timers,
  SnowScene scene,
  String during,
) async {
  final before = scene.steps;
  await _expectNoSnowWork(tester, timers, const Duration(seconds: 30), during);
  expect(scene.steps, before, reason: 'the snow moved $during');
}

Future<void> _expectMovingAgain(
  WidgetTester tester,
  SnowScene scene,
  String after,
) async {
  final before = scene.steps;
  await _snowFor(tester, const Duration(seconds: 1));
  expect(
    scene.steps,
    greaterThan(before + 20),
    reason: 'the snow did not go on $after',
  );
}

const _home = Rect.fromLTWH(200, 120, 1024, 800);

typedef _Snapshot = ({
  List<double> xs,
  List<double> ys,
  List<double> ground,
  List<double> ledge,
  int loose,
});

_Snapshot _snapshot(SnowScene scene) {
  final ledge = scene.ledges.single.bank;
  return (
    xs: List.of(scene.flakes.x),
    ys: List.of(scene.flakes.y),
    ground: [
      for (var x = 2.0; x < scene.ground.width; x += 8) scene.ground.depthAt(x),
    ],
    ledge: [for (var x = 2.0; x < ledge.width; x += 8) ledge.depthAt(x)],
    loose: scene.flakes.loose,
  );
}

double _settled(SnowScene scene) =>
    scene.ground.amount +
    scene.ledges.fold(0.0, (sum, edge) => sum + edge.bank.amount);

Future<_Snapshot> _windowRun(
  WidgetTester tester,
  List<List<Rect>> bursts,
) async {
  final bounds = StreamController<Rect>.broadcast();
  addTearDown(bounds.close);
  final container = _container(
    extra: [windowBoundsProvider.overrideWithValue(bounds.stream)],
  );
  await tester.pumpWidget(_app(container, const _OneLedge()));
  final scene = _sceneOf(tester)!;
  await tester.pump();
  bounds.add(_home);
  await _snowFor(tester, const Duration(seconds: 1));
  for (final burst in bursts) {
    for (final rect in burst) {
      bounds.add(rect);
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
  await _snowFor(tester, const Duration(seconds: 1));
  final taken = _snapshot(scene);
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  return taken;
}

double _deepest(SnowBank bank, double from, double to) {
  var deepest = 0.0;
  for (var x = max(0.0, from); x < min(bank.width, to); x += 1) {
    deepest = max(deepest, bank.depthAt(x));
  }
  return deepest;
}

double _meanDepth(SnowBank bank, double from, double to) {
  var sum = 0.0;
  var count = 0;
  for (var x = max(0.0, from); x < min(bank.width, to); x += 1) {
    sum += bank.depthAt(x);
    count++;
  }
  return count == 0 ? 0 : sum / count;
}

Duration _stamp = Duration.zero;

Future<void> _drag(
  WidgetTester tester,
  TestGesture mouse,
  Offset from,
  Offset to,
  Duration length,
) async {
  final ticks = length.inMicroseconds ~/ _tick.inMicroseconds;
  _stamp += const Duration(seconds: 1);
  await mouse.moveTo(from, timeStamp: _stamp);
  await tester.pump(_tick);
  for (var i = 1; i <= ticks; i++) {
    _stamp += _tick;
    await mouse.moveTo(Offset.lerp(from, to, i / ticks)!, timeStamp: _stamp);
    await tester.pump(_tick);
  }
}

class _WordStage extends StatefulWidget {
  const _WordStage({required this.show, this.lift = 0});

  final _WordShow show;
  final double lift;

  @override
  State<_WordStage> createState() => _WordStageState();
}

class _WordStageState extends State<_WordStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void initState() {
    super.initState();
    widget.show.spinning.addListener(_spinningChanged);
  }

  @override
  void dispose() {
    widget.show.spinning.removeListener(_spinningChanged);
    _spin.dispose();
    super.dispose();
  }

  void _spinningChanged() {
    if (widget.show.spinning.value) {
      unawaited(_spin.repeat());
    } else {
      _spin.stop();
    }
  }

  @override
  Widget build(BuildContext context) => _CountedWalks(
    walks: widget.show.walks,
    child: Stack(
      children: [
        ValueListenableBuilder<int>(
          valueListenable: widget.show.moves,
          builder: (context, moves, _) => Positioned(
            left: 380 + moves * 4,
            bottom: (moves.isOdd ? 8 : 400) + widget.lift,
            child: const Text(_WordShow.words),
          ),
        ),
        Positioned(
          left: 20,
          top: 20,
          width: 160,
          height: 200,
          child: SingleChildScrollView(
            controller: widget.show.scroll,
            child: const Padding(
              padding: EdgeInsets.only(top: 100, bottom: 600),
              child: Text(_WordShow.scrolled),
            ),
          ),
        ),
        Positioned(
          right: 20,
          top: 20,
          width: 80,
          height: 80,
          child: RotationTransition(
            turns: _spin,
            child: const ColoredBox(color: Color(0xFF202020)),
          ),
        ),
        Positioned(
          right: 20,
          top: 120,
          width: 80,
          height: 6,
          child: ValueListenableBuilder<double>(
            valueListenable: widget.show.progress,
            builder: (context, played, _) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: played,
              child: const ColoredBox(color: Color(0xFF808080)),
            ),
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: widget.show.dialog,
          builder: (context, open, _) => open
              ? const SwiftieModal(child: Text('Placeholder question'))
              : const SizedBox.shrink(),
        ),
      ],
    ),
  );
}

final class _WordShow {
  _WordShow(this.tester);

  static const words = 'Placeholder words that move';
  static const scrolled = 'Placeholder words that scroll';

  final WidgetTester tester;
  final _Walks walks = _Walks();
  final ValueNotifier<int> moves = ValueNotifier(0);
  final ValueNotifier<bool> spinning = ValueNotifier(false);
  final ValueNotifier<bool> dialog = ValueNotifier(false);
  final ValueNotifier<double> progress = ValueNotifier(0.1);
  final ScrollController scroll = ScrollController();
  ProviderContainer? _snow;
  void Function()? _firstAfterFrame;
  bool _gone = false;

  ProviderContainer get container => _snow!;
  SnowScene? get scene => _sceneOf(tester);

  void _afterFrame(Duration _) {
    if (_gone) {
      return;
    }
    final act = _firstAfterFrame;
    _firstAfterFrame = null;
    act?.call();
    tester.binding.addPostFrameCallback(_afterFrame);
  }

  Future<void> mount({Season? season = _winter, double lift = 0}) async {
    if (_snow == null) {
      _snow = _container(
        season: season,
        extra: [audioControllerProvider.overrideWith(_Clip.new)],
      );
      tester.binding.addPostFrameCallback(_afterFrame);
    }
    await tester.pumpWidget(
      _app(
        container,
        AttentionListener(
          child: _WordStage(show: this, lift: lift),
        ),
        figures: SnowFigureSize.large,
      ),
    );
  }

  Future<void> remove() async {
    _gone = true;
    calm(on: false);
    comeBack();
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    moves.dispose();
    spinning.dispose();
    dialog.dispose();
    progress.dispose();
    scroll.dispose();
  }

  void calm({required bool on}) => on
      ? tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true)
      : tester.platformDispatcher.clearAccessibilityFeaturesTestValue();

  void goBehind() =>
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);

  void hide() {
    goBehind();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  }

  void comeBack() {
    if (tester.binding.lifecycleState == AppLifecycleState.hidden) {
      goBehind();
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  }

  void move() => moves.value++;

  void scrollBy(double distance) => scroll.jumpTo(scroll.offset + distance);

  void firstAfterFrame(void Function() act) => _firstAfterFrame = act;

  void playClip() => (container.read(audioControllerProvider.notifier) as _Clip)
      .sound(playing: true);

  void redrawBar() => progress.value = progress.value > 0.5 ? 0.1 : 0.9;

  Future<void> frame() => tester.pump();

  Future<void> frames(int milliseconds) =>
      _framesFor(tester, Duration(milliseconds: milliseconds));

  Future<void> quiet(int milliseconds) =>
      tester.binding.delayed(Duration(milliseconds: milliseconds));

  Future<void> poll(int milliseconds) async {
    for (var spent = 0; spent < milliseconds; spent += 50) {
      redrawBar();
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  List<Rect> get _drawn => [
    tester.getRect(find.text(words)),
    tester.getRect(find.text(scrolled)),
  ];

  List<String> faults({
    required int reads,
    required int fewest,
    required int most,
    required bool knows,
    required bool clear,
  }) {
    final known = scene!.text;
    return [
      if (reads < fewest || reads > most)
        'read the words $reads times, not $fewest to $most',
      if (known.toSet().containsAll(_drawn) != knows)
        knows ? 'does not know where the words are' : 'read the words early',
      if (clear)
        for (final figure in _standing(scene!))
          if (_drawn.any(figure.box.overlaps))
            '${figure.kind} stands on the words',
    ];
  }
}

typedef _WordRow = ({
  String when,
  Future<void> Function(_WordShow show) given,
  Future<void> Function(_WordShow show) then,
  int fewest,
  int most,
  bool knows,
  bool clear,
});

_WordRow _row(
  String when, {
  required Future<void> Function(_WordShow show) given,
  required Future<void> Function(_WordShow show) then,
  required int fewest,
  required int most,
  bool knows = true,
  bool clear = true,
}) => (
  when: when,
  given: given,
  then: then,
  fewest: fewest,
  most: most,
  knows: knows,
  clear: clear,
);

Future<void> _falling(_WordShow show) async {
  await show.mount();
  await show.frames(1500);
}

Future<void> _stillScene(_WordShow show) async {
  show.calm(on: true);
  await show.mount();
  await show.frames(200);
  await show.quiet(2000);
}

Future<void> _stillAnimated(_WordShow show) async {
  await _stillScene(show);
  show.spinning.value = true;
  await show.frames(1500);
}

Future<void> _underDialog(_WordShow show) async {
  await _falling(show);
  show.dialog.value = true;
  await show.frames(1500);
  await show.quiet(2000);
}

Future<void> _behind(_WordShow show) async {
  await _falling(show);
  show.goBehind();
  await show.frames(100);
}

final List<_WordRow> _wordTable = [
  _row(
    'snow falls and nothing changes for 3 seconds',
    given: _falling,
    then: (show) => show.frames(3000),
    fewest: 5,
    most: 7,
  ),
  _row(
    'snow falls and words move in place',
    given: _falling,
    then: (show) async {
      show.move();
      await show.frames(600);
    },
    fewest: 1,
    most: 2,
    clear: false,
  ),
  _row(
    'snow falls and another screen takes over',
    given: _falling,
    then: (show) => show.mount(lift: 40),
    fewest: 1,
    most: 1,
    clear: false,
  ),
  _row(
    'snow falls and the screen scrolls',
    given: _falling,
    then: (show) async {
      show.scrollBy(30);
      await show.frame();
    },
    fewest: 1,
    most: 1,
  ),
  _row(
    'snow falls and the window is resized',
    given: _falling,
    then: (show) async {
      _sizeWindow(show.tester, const Size(1100, 760));
      await show.frame();
    },
    fewest: 1,
    most: 1,
    clear: false,
  ),
  _row(
    'words move just before a dialog stops the snow',
    given: _falling,
    then: (show) async {
      show.move();
      await show.frame();
      show.dialog.value = true;
      await show.frames(80);
    },
    fewest: 1,
    most: 3,
  ),
  _row(
    'a dialog is open and one frame moves the words',
    given: _underDialog,
    then: (show) async {
      show.move();
      await show.frame();
    },
    fewest: 1,
    most: 1,
  ),
  _row(
    'words move just before a dialog stops the snow and no frame follows',
    given: _falling,
    then: (show) async {
      show.move();
      await show.frame();
      show.dialog.value = true;
      await show.frame();
      await show.frame();
      await show.frame();
      await show.quiet(3000);
    },
    fewest: 1,
    most: 3,
  ),
  _row(
    'a dialog is open and nothing is drawn for 30 seconds',
    given: _underDialog,
    then: (show) => show.quiet(30000),
    fewest: 0,
    most: 0,
  ),
  _row(
    'words move just before a dialog closes and snow falls again',
    given: _underDialog,
    then: (show) async {
      show.redrawBar();
      await show.frame();
      await show.quiet(100);
      show.move();
      await show.frame();
      show.dialog.value = false;
      await show.frames(700);
    },
    fewest: 2,
    most: 4,
    clear: false,
  ),
  _row(
    'words move just before reduced motion stills the snow',
    given: _falling,
    then: (show) async {
      show.move();
      await show.frame();
      show.calm(on: true);
      await show.frame();
      await show.frame();
      await show.quiet(6000);
    },
    fewest: 1,
    most: 3,
  ),
  _row(
    'words move just before a slow computer stills the snow',
    given: _falling,
    then: (show) async {
      show.move();
      await show.frame();
      show.tester.platformDispatcher.onReportTimings?.call([
        for (var frame = 0; frame < 540; frame++) _slowFrame,
      ]);
      await show.frame();
      await show.frame();
      await show.quiet(6000);
    },
    fewest: 1,
    most: 3,
  ),
  _row(
    'still snow and nothing is drawn for 30 seconds',
    given: _stillScene,
    then: (show) => show.quiet(30000),
    fewest: 0,
    most: 0,
  ),
  _row(
    'still snow and one frame moves the words',
    given: _stillScene,
    then: (show) async {
      show.move();
      await show.frame();
    },
    fewest: 1,
    most: 1,
  ),
  _row(
    'still snow and two frames in a row move the words',
    given: _stillScene,
    then: (show) async {
      show.move();
      await show.frame();
      show.move();
      await show.frame();
    },
    fewest: 2,
    most: 2,
  ),
  _row(
    'still snow and another screen takes over just after a read',
    given: _stillScene,
    then: (show) async {
      show.redrawBar();
      await show.frame();
      await show.quiet(100);
      await show.mount(lift: 40);
    },
    fewest: 2,
    most: 2,
  ),
  _row(
    'still snow and the screen scrolls just after a read',
    given: _stillScene,
    then: (show) async {
      show.redrawBar();
      await show.frame();
      await show.quiet(100);
      show.scrollBy(30);
      await show.frame();
    },
    fewest: 2,
    most: 2,
  ),
  _row(
    'still snow and the screen scrolls itself right after a frame',
    given: _stillScene,
    then: (show) async {
      show
        ..redrawBar()
        ..firstAfterFrame(() => show.scrollBy(30));
      await show.frame();
      await show.frame();
      await show.quiet(3000);
    },
    fewest: 1,
    most: 2,
  ),
  _row(
    'still snow under a 3 second animation',
    given: _stillAnimated,
    then: (show) => show.frames(3000),
    fewest: 5,
    most: 7,
  ),
  _row(
    'still snow and words move during an animation',
    given: _stillAnimated,
    then: (show) async {
      show.move();
      await show.frames(560);
    },
    fewest: 1,
    most: 2,
  ),
  _row(
    'still snow and words move as an animation ends',
    given: _stillAnimated,
    then: (show) async {
      final before = show.walks.count;
      for (var waited = 0; waited < 60; waited++) {
        if (show.walks.count != before) {
          break;
        }
        await show.frames(16);
      }
      show
        ..move()
        ..spinning.value = false;
      await show.frame();
      await show.quiet(3000);
    },
    fewest: 2,
    most: 2,
  ),
  _row(
    'still snow and another screen takes over during an animation',
    given: _stillAnimated,
    then: (show) => show.mount(lift: 40),
    fewest: 1,
    most: 1,
  ),
  _row(
    'still snow under 3 seconds of redraws with nothing ticking',
    given: _stillScene,
    then: (show) => show.poll(3000),
    fewest: 5,
    most: 7,
  ),
  _row(
    'the last of many redraws moves the words, and one more frame is drawn',
    given: _stillScene,
    then: (show) async {
      await show.poll(1000);
      show.move();
      await show.frame();
      await show.quiet(3000);
      show.redrawBar();
      await show.frame();
    },
    fewest: 3,
    most: 5,
  ),
  _row(
    'words move and an animation runs behind another window',
    given: _behind,
    then: (show) async {
      show
        ..spinning.value = true
        ..move();
      await show.frames(2000);
      await show.mount(lift: 40);
      show.scrollBy(30);
      await show.frames(500);
    },
    fewest: 0,
    most: 0,
    knows: false,
    clear: false,
  ),
  _row(
    'the app comes back from behind another window',
    given: _behind,
    then: (show) async {
      show.move();
      await show.frames(1000);
      show.comeBack();
      await show.frame();
    },
    fewest: 1,
    most: 1,
  ),
  _row(
    'the app comes back from being hidden, where no frame was drawn',
    given: _falling,
    then: (show) async {
      show
        ..hide()
        ..move();
      await show.frames(1000);
      show.comeBack();
      await show.frame();
    },
    fewest: 1,
    most: 1,
  ),
  _row(
    'the app comes back to still snow under an animation',
    given: _stillAnimated,
    then: (show) async {
      show
        ..goBehind()
        ..move();
      await show.frames(1000);
      show.comeBack();
      await show.frames(1000);
    },
    fewest: 2,
    most: 3,
  ),
  _row(
    'the snow goes still behind another window',
    given: _behind,
    then: (show) async {
      show
        ..move()
        ..calm(on: true);
      await show.frames(1000);
    },
    fewest: 0,
    most: 0,
    knows: false,
    clear: false,
  ),
  _row(
    'the app comes back to snow that went still behind another window',
    given: _behind,
    then: (show) async {
      show
        ..move()
        ..calm(on: true);
      await show.frames(1000);
      show.comeBack();
      await show.frames(32);
      await show.quiet(3000);
    },
    fewest: 1,
    most: 2,
  ),
  _row(
    'the app comes back to a dialog',
    given: _underDialog,
    then: (show) async {
      show
        ..goBehind()
        ..move();
      await show.frames(1000);
      show.comeBack();
      await show.frame();
    },
    fewest: 1,
    most: 1,
  ),
  _row(
    'nobody has touched the app for five minutes',
    given: (show) async {
      await _falling(show);
      await _quietFor(show.tester, AttentionController.awayAfter);
      await show.frame();
    },
    then: (show) async {
      show.move();
      await show.frames(1000);
    },
    fewest: 0,
    most: 0,
    knows: false,
    clear: false,
  ),
  _row(
    'winter starts behind another window',
    given: (show) async {
      await show.mount(season: null);
      show.goBehind();
      await show.frame();
    },
    then: (show) async {
      _setSeason(show.container, _winter);
      await show.frame();
      await show.frames(1000);
    },
    fewest: 1,
    most: 1,
  ),
  _row(
    'winter ends and starts again',
    given: _falling,
    then: (show) async {
      _setSeason(show.container, null);
      await show.frame();
      show.move();
      await show.frame();
      _setSeason(show.container, _winter);
      await show.frame();
      await show.frame();
    },
    fewest: 1,
    most: 2,
  ),
  _row(
    'the mouse crosses an open dialog, then one frame moves the words',
    given: _underDialog,
    then: (show) async {
      final mouse = await show.tester.createGesture(
        kind: PointerDeviceKind.mouse,
      );
      await mouse.addPointer(location: const Offset(300, 300));
      await mouse.moveTo(const Offset(305, 300));
      await show.frames(100);
      await show.quiet(2000);
      for (var x = 310; x <= 400; x += 10) {
        await mouse.moveTo(Offset(x.toDouble(), 300));
        await show.quiet(20);
      }
      show.move();
      await show.frame();
      await show.quiet(5000);
      await mouse.removePointer();
    },
    fewest: 1,
    most: 4,
  ),
  _row(
    'a clip starts over still snow and the words move 100 ms later',
    given: _stillScene,
    then: (show) async {
      show.playClip();
      await show.frame();
      await show.quiet(100);
      show.move();
      await show.frame();
      await show.quiet(5000);
    },
    fewest: 1,
    most: 2,
  ),
  _row(
    'another screen takes over still snow and its next frame moves the words',
    given: _stillScene,
    then: (show) async {
      await show.mount(lift: 40);
      show.move();
      await show.frame();
      await show.quiet(5000);
    },
    fewest: 2,
    most: 3,
  ),
  _row(
    'one wheel notch over still snow and the words move 100 ms later',
    given: _stillScene,
    then: (show) async {
      final mouse = TestPointer(1, PointerDeviceKind.mouse);
      await show.tester.sendEventToBinding(mouse.hover(const Offset(60, 80)));
      await show.quiet(2000);
      await show.tester.sendEventToBinding(mouse.scroll(const Offset(0, 20)));
      await show.frame();
      await show.quiet(100);
      show.move();
      await show.frame();
      await show.quiet(5000);
    },
    fewest: 1,
    most: 3,
  ),
  _row(
    'reduced motion stills the snow and the next frame moves the words',
    given: _falling,
    then: (show) async {
      show.calm(on: true);
      await show.frame();
      show.move();
      await show.frame();
      await show.quiet(5000);
    },
    fewest: 2,
    most: 3,
  ),
  _row(
    'a slow computer stills the snow and the next frame moves the words',
    given: _falling,
    then: (show) async {
      show.tester.platformDispatcher.onReportTimings?.call([
        for (var frame = 0; frame < 540; frame++) _slowFrame,
      ]);
      await show.frame();
      show.move();
      await show.frame();
      await show.quiet(5000);
    },
    fewest: 2,
    most: 3,
  ),
];

void main() {
  testWidgets('the snow reads the words in every situation as the table says', (
    tester,
  ) async {
    final wrong = <String>[];
    for (final row in _wordTable) {
      _sizeWindow(tester, const Size(1024, 800));
      final show = _WordShow(tester);
      await row.given(show);
      final before = show.walks.count;
      await row.then(show);
      final reads = (show.walks.count - before) / _walksPerRead;
      wrong.addAll([
        for (final fault in show.faults(
          reads: reads.ceil(),
          fewest: row.fewest,
          most: row.most,
          knows: row.knows,
          clear: row.clear,
        ))
          '${row.when}: the snow $fault',
      ]);
      await show.remove();
    }
    expect(wrong, isEmpty, reason: wrong.join('\n'));
  }, semanticsEnabled: false);

  testWidgets('snow never stays where the last screen had its edges', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(1024, 800));
    final container = _container();
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container, const _OneLedge(), host: false));
    final plain = await _picture(tester);
    final screen = ValueNotifier<Widget>(const _TwoLedges());
    addTearDown(screen.dispose);
    await tester.pumpWidget(
      _app(
        container,
        ValueListenableBuilder<Widget>(
          valueListenable: screen,
          builder: (context, shown, _) => shown,
        ),
      ),
    );
    final scene = _sceneOf(tester)!;
    await _snowFor(tester, const Duration(seconds: 5));
    expect(scene.ledges, hasLength(2));

    screen.value = const _OneLedge();
    await tester.pump();
    await tester.pump();

    expect(scene.ledges, hasLength(1));
    final ledgeBox = tester.getRect(
      find.descendant(
        of: find.byKey(_OneLedge.ledgeKey),
        matching: find.byType(ColoredBox),
      ),
    );
    expect(scene.ledges.single.box, ledgeBox);

    final snowy = await _picture(tester);
    for (final old in const [_TwoLedges.first, _TwoLedges.second]) {
      final band = Rect.fromLTRB(old.left, old.top - 16, old.right, old.bottom);
      for (var y = band.top.toInt(); y < band.bottom; y++) {
        for (var x = band.left.toInt(); x < band.right; x++) {
          final spot = Offset(x + 0.5, y + 0.5);
          if (_argbAt(snowy, x, y) != _argbAt(plain, x, y)) {
            expect(
              _nearFlake(scene, spot),
              isTrue,
              reason: 'snow at $spot where the last screen had an edge',
            );
          }
        }
      }
    }

    final landed = await _landings(tester, scene, const Duration(seconds: 20));
    expect(landed, isNotEmpty);
    for (final spot in landed) {
      expect(
        _onBox(_OneLedge.rect, spot) || _onGround(scene, spot),
        isTrue,
        reason: 'a flake landed at $spot, away from every edge',
      );
    }
    expect(landed.where((spot) => _onBox(_OneLedge.rect, spot)), isNotEmpty);
  });
  testWidgets('snow follows an edge that scrolls, moves and is resized', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(1024, 800));
    final container = _container();
    addTearDown(container.dispose);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final darkCap = SnowPalette.of(Brightness.dark, SnowPalette.neutralEra).cap;
    final lightCap = SnowPalette.of(
      Brightness.light,
      SnowPalette.neutralEra,
    ).cap;
    Widget shown({double left = 80, ThemeData? theme, double textScale = 1}) =>
        _app(
          container,
          _Scrolling(controller: controller, left: left),
          theme: theme,
          textScale: textScale,
        );

    await tester.pumpWidget(shown());
    await _snowFor(tester, const Duration(seconds: 1));
    await _expectSnowOnTheBox(
      tester,
      cap: darkCap,
      otherCap: lightCap,
      after: 'at first',
    );

    controller.jumpTo(120);
    await _expectSnowOnTheBox(
      tester,
      cap: darkCap,
      otherCap: lightCap,
      after: 'after scrolling',
    );

    await tester.pumpWidget(shown(left: 300));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 200));
    await _expectSnowOnTheBox(
      tester,
      cap: darkCap,
      otherCap: lightCap,
      after: 'after moving',
    );

    for (final size in const [
      Size(686, 571),
      Size(1900, 1200),
      Size(1024, 800),
    ]) {
      tester.view.physicalSize = size;
      await tester.pump();
      await _expectSnowOnTheBox(
        tester,
        cap: darkCap,
        otherCap: lightCap,
        after: 'at $size',
      );
    }

    await tester.pumpWidget(shown(left: 300, theme: AppTheme.light));
    await _expectSnowOnTheBox(
      tester,
      cap: lightCap,
      otherCap: darkCap,
      after: 'in light',
    );

    await tester.pumpWidget(
      shown(left: 300, theme: AppTheme.light, textScale: 1.5),
    );
    await _expectSnowOnTheBox(
      tester,
      cap: lightCap,
      otherCap: darkCap,
      after: 'in large text',
    );
  });
  testWidgets('a click through snow and a splat reaches the button under it', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(1024, 800));
    final container = _container();
    addTearDown(container.dispose);
    var presses = 0;
    await tester.pumpWidget(
      _app(
        container,
        Center(
          child: ElevatedButton(
            onPressed: () => presses++,
            child: const Text('Press'),
          ),
        ),
      ),
    );
    final scene = _sceneOf(tester)!;
    await _snowFor(tester, const Duration(seconds: 1));
    final middle = tester.getCenter(find.byType(ElevatedButton));
    scene.toss(at: middle, velocity: const Offset(0, -30), amount: 3);
    scene.splatAt(middle.dx, middle.dy);
    await tester.pump(_tick);
    expect(scene.flakes.loose, greaterThan(0));
    expect(scene.splats, hasLength(1));

    await tester.tap(
      find.byType(ElevatedButton),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(_tick);

    expect(presses, 1);
    expect(scene.grip, isNull);
    expect(scene.playerBalls, isEmpty);
  });

  testWidgets(
    'a ball can be gathered beside the words of a page that scrolls',
    (tester) async {
      _sizeWindow(tester, const Size(1024, 800));
      final container = _container();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        _app(
          container,
          const _LongPage(),
          theme: AppTheme.dark.copyWith(
            platform: defaultTargetPlatform,
            scrollbarTheme: const ScrollbarThemeData(
              thumbVisibility: WidgetStatePropertyAll(true),
              thickness: WidgetStatePropertyAll(12),
              crossAxisMargin: 0,
            ),
          ),
        ),
      );
      await _snowFor(tester, const Duration(seconds: 1));
      expect(find.bySubtype<RawScrollbar>(), findsOneWidget);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(5, 5));
      addTearDown(mouse.removePointer);
      final gathered = [
        for (final place in [
          _LongPage.empty,
          _LongPage.words.center,
          _LongPage.button,
          _LongPage.scrollbar,
        ])
          await _gathersAt(tester, mouse, place),
      ];
      expect(gathered, [true, false, false, false]);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('the cursor is a hand only where a ball can be gathered', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(1024, 800));
    final container = _container();
    addTearDown(container.dispose);
    final screen = ValueNotifier<Widget>(const _Places());
    addTearDown(screen.dispose);
    await tester.pumpWidget(_app(container, _Shown(screen)));
    await _snowFor(tester, const Duration(seconds: 1));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(5, 5));
    addTearDown(mouse.removePointer);
    final snow = Offset(_Places.ledge.center.dx, _Places.ledge.top - 3);
    final places = [
      _Places.empty,
      _Places.words.center,
      _Places.button,
      _Places.field.center,
      snow,
    ];
    final cursors = <MouseCursor?>[];
    for (final place in places) {
      await mouse.moveTo(place);
      await tester.pump();
      await tester.pump();
      cursors.add(_cursor);
    }
    expect(cursors, [
      SystemMouseCursors.grab,
      SystemMouseCursors.basic,
      SystemMouseCursors.click,
      SystemMouseCursors.text,
      SystemMouseCursors.grab,
    ]);
    final gathered = [
      for (final place in places) await _gathersAt(tester, mouse, place),
    ];
    expect(gathered, [true, false, false, false, true]);

    await _snowFor(tester, const Duration(seconds: 2));
    screen.value = const _Places(dialog: true);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await mouse.moveTo(_Places.empty + const Offset(0, 400));
    await tester.pump();
    await mouse.moveTo(_Places.empty);
    await tester.pump();
    await tester.pump();
    expect(_cursor, isNot(SystemMouseCursors.grab));
    expect(await _gathersAt(tester, mouse, _Places.empty), isFalse);
  });

  testWidgets(
    'less snow falls while a clip plays and none in front of a dialog',
    (tester) async {
      _sizeWindow(tester, const Size(1024, 800));
      final container = _container(
        extra: [audioControllerProvider.overrideWith(_Clip.new)],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        _app(container, const _Places(dialog: true), host: false),
      );
      await tester.pump(const Duration(seconds: 1));
      final plain = await _picture(tester);
      final screen = ValueNotifier<Widget>(const _Places());
      addTearDown(screen.dispose);
      await tester.pumpWidget(_app(container, _Shown(screen)));
      final scene = _sceneOf(tester)!;
      await _snowFor(tester, const Duration(seconds: 1));
      final full = scene.flakes.wanted;
      final clip = container.read(audioControllerProvider.notifier) as _Clip;

      clip.sound(playing: true);
      await tester.pump(_tick);
      expect(scene.flakes.wanted, (full * 0.45).round());

      clip.sound(playing: false);
      await tester.pump(_tick);
      expect(scene.flakes.wanted, full);

      scene.toss(
        at: tester.getCenter(find.byType(SnowLedge)),
        velocity: const Offset(0, -200),
        amount: 4,
      );
      screen.value = const _Places(dialog: true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final snowy = await _picture(tester);
      final over = tester.getRect(find.byKey(_Places.question)).inflate(20);
      final differing = <Offset>[];
      for (var y = over.top.toInt(); y < over.bottom; y++) {
        for (var x = over.left.toInt(); x < over.right; x++) {
          if (_argbAt(snowy, x, y) != _argbAt(plain, x, y)) {
            differing.add(Offset(x + 0.5, y + 0.5));
          }
        }
      }
      expect(differing, isEmpty);
    },
  );
  testWidgets('snow figures stand clear of words and buttons', (tester) async {
    _sizeWindow(tester, const Size(1024, 800));
    final container = _container();
    addTearDown(container.dispose);
    final screen = ValueNotifier<Widget>(const _Busy());
    addTearDown(screen.dispose);
    Widget shown({List<Widget> above = const []}) => _app(
      container,
      _Shown(screen),
      above: above,
      figures: SnowFigureSize.large,
    );
    await tester.pumpWidget(shown());
    final scene = _sceneOf(tester)!;
    await _snowFor(tester, const Duration(seconds: 2));
    _expectClear(tester, scene, 'at 1024 by 800');
    expect(_standing(scene), isNotEmpty);
    final snowman = _standing(scene)
        .firstWhere((figure) => figure.kind == SnowFigureKind.snowman)
        .box;

    for (final size in const [Size(686, 571), Size(1900, 1200)]) {
      tester.view.physicalSize = size;
      await _snowFor(tester, const Duration(seconds: 2));
      _expectClear(tester, scene, 'at $size');
    }
    tester.view.physicalSize = const Size(1024, 800);
    await _snowFor(tester, const Duration(seconds: 2));

    final bubble = Rect.fromCenter(
      center: snowman.center,
      width: 160,
      height: 30,
    );
    await tester.pumpWidget(
      shown(
        above: [
          Positioned.fromRect(
            rect: bubble,
            child: const Text('Placeholder bubble'),
          ),
        ],
      ),
    );
    await _snowFor(tester, const Duration(seconds: 2));
    _expectClear(tester, scene, 'under a bubble');
    for (final figure in _standing(scene)) {
      expect(figure.box.overlaps(bubble), isFalse);
    }

    await tester.pumpWidget(shown());
    await _snowFor(tester, const Duration(seconds: 2));
    expect(
      _standing(scene).where(
        (figure) =>
            figure.kind == SnowFigureKind.snowman && figure.box == snowman,
      ),
      hasLength(1),
    );

    screen.value = const _Busy(bottomLine: true);
    await _snowFor(tester, const Duration(seconds: 2));
    expect(_standing(scene), isEmpty);
  });
  testWidgets('the settled snow lies under no words', (tester) async {
    _sizeWindow(tester, const Size(686, 571));
    for (final (name, theme) in [
      ('dark', AppTheme.dark),
      ('light', AppTheme.light),
    ]) {
      final container = _container();
      addTearDown(container.dispose);
      await tester.pumpWidget(
        _app(container, const _WordsOnTheGround(), theme: theme),
      );
      final scene = _sceneOf(tester)!;
      await _snowFor(tester, const Duration(seconds: 20));
      final words = tester.getRect(find.text(_WordsOnTheGround.words));
      final height = scene.size.height;
      expect(
        height - scene.ground.depthAt(words.center.dx),
        lessThan(words.bottom - 4),
        reason: 'the ground is not deep enough to reach the words ($name)',
      );
      final snowy = await _picture(tester);
      final inside = [
        for (var y = words.top.ceil(); y < words.bottom.floor(); y++)
          for (var x = words.left.ceil(); x < words.right.floor(); x++)
            if (!_nearFlake(scene, Offset(x + 0.5, y + 0.5))) (x, y),
      ];
      final bottomRow = height.floor() - 2;
      final beside = [
        for (var x = words.right.ceil() + 12; x < scene.size.width - 2; x++)
          if (!_nearFlake(scene, Offset(x + 0.5, bottomRow + 0.5))) x,
      ];

      await tester.pumpWidget(
        _app(container, const _WordsOnTheGround(), theme: theme, host: false),
      );
      final plain = await _picture(tester);

      final changed = [
        for (final (x, y) in inside)
          if (!_sameColour(_argbAt(snowy, x, y), _argbAt(plain, x, y))) (x, y),
      ];
      expect(inside.length, greaterThan(words.width * words.height * 0.8));
      expect(
        changed,
        isEmpty,
        reason: 'snow lies behind the words in the $name theme',
      );
      final grounded = beside.where(
        (x) => !_sameColour(
          _argbAt(snowy, x, bottomRow),
          _argbAt(plain, x, bottomRow),
          within: 24,
        ),
      );
      expect(
        grounded.length,
        greaterThan(beside.length * 0.9),
        reason: 'the ground is missing beside the words ($name)',
      );
    }
  });

  testWidgets('the settled snow makes way for letters, not for empty boxes', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(686, 571));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final container = _container();
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container, const _FieldOnTheGround()));
    final scene = _sceneOf(tester)!;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    Rect gapOf(Rect box) => scene.text
        .where((words) => words.overlaps(box))
        .fold(
          Rect.zero,
          (all, words) => all == Rect.zero ? words : all.expandToInclude(words),
        );
    expect(gapOf(_FieldOnTheGround.field), Rect.zero);
    expect(
      gapOf(_FieldOnTheGround.titleBox).width,
      closeTo(_FieldOnTheGround.title.length * 14, 1),
    );

    await tester.enterText(find.byType(TextField), 'Placeholder');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final typed = gapOf(_FieldOnTheGround.field);
    expect(typed.left, closeTo(_FieldOnTheGround.field.left, 1));
    expect(typed.width, inInclusiveRange(100, 300));
  });

  testWidgets('still snow redraws round the words of a new screen', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(686, 571));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final container = _container();
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container, const SizedBox.expand()));
    final scene = _sceneOf(tester)!;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.pumpWidget(_app(container, const _WordsOnTheGround()));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final words = tester.getRect(find.text(_WordsOnTheGround.words));
    expect(scene.text, contains(words));
    final snowy = await _picture(tester);

    void repaintAll(RenderObject node) {
      node
        ..markNeedsPaint()
        ..visitChildren(repaintAll);
    }

    repaintAll(tester.binding.rootElement!.renderObject!);
    await tester.pump();
    final redrawn = await _picture(tester);
    var stale = 0;
    for (var i = 0; i < snowy.pixels.length; i++) {
      if (snowy.pixels[i] != redrawn.pixels[i]) {
        stale++;
      }
    }
    expect(stale, 0, reason: 'a snow layer kept the last screen\'s words');

    await tester.pumpWidget(
      _app(container, const _WordsOnTheGround(), host: false),
    );
    final plain = await _picture(tester);
    final inside = [
      for (var y = words.top.ceil(); y < words.bottom.floor(); y++)
        for (var x = words.left.ceil(); x < words.right.floor(); x++)
          if (!_nearFlake(scene, Offset(x + 0.5, y + 0.5))) (x, y),
    ];
    final changed = [
      for (final (x, y) in inside)
        if (!_sameColour(_argbAt(snowy, x, y), _argbAt(plain, x, y))) (x, y),
    ];
    expect(inside.length, greaterThan(words.width * words.height * 0.8));
    expect(changed, isEmpty, reason: 'still snow lies behind the new words');
  });

  testWidgets('snow that is not falling reads words that change in place', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(686, 571));
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final container = _container();
    addTearDown(container.dispose);
    final screen = ValueNotifier<Widget>(const SizedBox.expand());
    addTearDown(screen.dispose);
    final bubble = ValueNotifier<Widget>(const SizedBox.shrink());
    addTearDown(bubble.dispose);
    await tester.pumpWidget(
      _app(
        container,
        _Shown(screen),
        above: [_Shown(bubble)],
        figures: SnowFigureSize.large,
      ),
    );
    final scene = _sceneOf(tester)!;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(_standing(scene), hasLength(2));

    screen.value = const _WordsOnTheGround();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final words = tester.getRect(find.text(_WordsOnTheGround.words));
    expect(scene.text, contains(words), reason: 'still snow missed the words');
    _expectClear(tester, scene, 'once words appeared under still snow');

    bubble.value = const Positioned(
      right: 16,
      bottom: 24,
      child: Text('Placeholder bubble'),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final said = tester.getRect(find.text('Placeholder bubble'));
    expect(scene.text, contains(said), reason: 'still snow missed the bubble');
    _expectClear(tester, scene, 'once a bubble appeared above still snow');
    _expectNoFrameScheduled(tester, 'once still snow read the new words');

    tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
    bubble.value = const SizedBox.shrink();
    screen.value = const SizedBox.expand();
    await _snowFor(tester, const Duration(seconds: 2));
    expect(scene.text, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();

    screen.value = const _WordsOnTheGround();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(
      scene.text,
      contains(tester.getRect(find.text(_WordsOnTheGround.words))),
      reason: 'snow coming back from behind another window read no words',
    );
    await tester.pump(_tick);
    expect(
      scene.text,
      contains(tester.getRect(find.text(_WordsOnTheGround.words))),
      reason: 'snow back from behind another window missed the words',
    );
    _expectClear(tester, scene, 'within one snow step of coming back');
    await _snowFor(tester, const Duration(seconds: 1));
    _expectClear(tester, scene, 'once the app came back to new words');

    screen.value = const SizedBox.expand();
    await _snowFor(tester, const Duration(seconds: 2));
    expect(scene.text, isEmpty);
    expect(_standing(scene), hasLength(2));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();

    screen.value = const _WordsOnTheGround();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(_tick);
    expect(
      scene.text,
      contains(tester.getRect(find.text(_WordsOnTheGround.words))),
      reason: 'snow back from being hidden missed the words',
    );
    _expectClear(tester, scene, 'within one snow step of coming back hidden');
    await _snowFor(tester, const Duration(seconds: 1));
    _expectClear(tester, scene, 'once the app came back hidden to new words');

    for (final (still, goStill) in <(String, void Function())>[
      (
        'reduced motion',
        () => tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true),
      ),
      (
        'a still pace',
        () => tester.platformDispatcher.onReportTimings?.call([
          for (var frame = 0; frame < 540; frame++) _slowFrame,
        ]),
      ),
    ]) {
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      screen.value = const SizedBox.expand();
      await _snowFor(tester, const Duration(seconds: 2));
      expect(scene.text, isEmpty);
      screen.value = const _WordsOnTheGround();
      await tester.pump();
      expect(scene.text, isEmpty, reason: 'falling snow read words early');
      goStill();
      await tester.pump();
      await tester.pump();
      final stilled = scene.steps;
      await tester.binding.delayed(const Duration(seconds: 6));
      expect(scene.steps, stilled, reason: '$still left the snow falling');
      expect(
        scene.text,
        contains(tester.getRect(find.text(_WordsOnTheGround.words))),
        reason: 'snow going still through $still missed words drawn as it fell',
      );
      _expectClear(tester, scene, 'once $still stilled the snow on new words');
      _expectNoFrameScheduled(tester, 'once $still stilled the snow');
    }
  });

  testWidgets(
    'the snow reads no words while nobody sees it and few while it is still',
    (tester) async {
      _sizeWindow(tester, const Size(1024, 800));
      final container = _container();
      addTearDown(container.dispose);
      final walks = _Walks();
      final spinning = ValueNotifier<bool>(true);
      addTearDown(spinning.dispose);
      final progress = ValueNotifier<double>(0);
      addTearDown(progress.dispose);
      await tester.pumpWidget(
        _app(
          container,
          _SpinningRecord(spinning: spinning, progress: progress, walks: walks),
          figures: SnowFigureSize.small,
        ),
      );
      final scene = _sceneOf(tester)!;
      await _snowFor(tester, const Duration(seconds: 1));
      expect(walks.count, greaterThan(0), reason: 'falling snow read nothing');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      final behind = walks.count;
      final steps = scene.steps;
      await _framesFor(tester, const Duration(seconds: 2));
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      expect(
        walks.count,
        behind,
        reason: 'the snow read words behind another window',
      );
      expect(scene.steps, steps);
      final back = walks.count;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _framesFor(tester, const Duration(seconds: 1));
      final still = walks.count;
      const spell = Duration(seconds: 3);
      await _framesFor(tester, spell);
      expect(tester.binding.transientCallbackCount, greaterThan(0));
      expect(
        walks.count - still,
        lessThanOrEqualTo(_walksPerRead * _readsInThreeSeconds),
        reason: 'still snow read the words on every frame of an animation',
      );
      expect(
        walks.count - back,
        lessThanOrEqualTo(_walksPerRead * _readsInFourSecondsAndBack),
        reason: 'the snow read the words on every frame of its return',
      );

      final before = walks.count;
      for (var waited = 0; walks.count == before; waited++) {
        expect(
          waited,
          lessThan(60),
          reason: 'still snow read no words for a second of an animation',
        );
        await tester.pump(_frame);
      }
      await tester.pump(_frame);
      spinning.value = false;
      await tester.pump();
      expect(
        scene.text,
        contains(tester.getRect(find.text(_SpinningRecord.after))),
        reason: 'still snow missed words that changed as the record stopped',
      );
      await tester.pump();
      _expectNoFrameScheduled(tester, 'once the record stopped');

      final polled = walks.count;
      for (var poll = 1; poll <= 60; poll++) {
        progress.value = poll / 60;
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(tester.binding.transientCallbackCount, 0);
      expect(
        walks.count - polled,
        lessThanOrEqualTo(_walksPerRead * _readsInThreeSeconds),
        reason: 'still snow read the words on every frame of a progress poll',
      );

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(100, 100));
      addTearDown(mouse.removePointer);
      await tester.pump(const Duration(seconds: 1));
      final hovered = walks.count;
      for (var move = 1; move <= 60; move++) {
        await mouse.moveTo(Offset(100 + move * 5.0, 100));
        _expectNoFrameScheduled(tester, 'as the mouse moved over still snow');
        await tester.pump(_frame);
      }
      expect(
        walks.count - hovered,
        lessThanOrEqualTo(_walksPerRead * _readsInOneSecond),
        reason: 'still snow read the words on every move of the mouse',
      );
    },
    semanticsEnabled: false,
  );

  testWidgets('falling snow redraws at most thirty one times a second', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(1024, 800));
    final container = _container();
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container, const _OneLedge()));
    final scene = _sceneOf(tester)!;
    await _snowFor(tester, const Duration(seconds: 1));
    final before = scene.steps;

    await _snowFor(tester, const Duration(seconds: 10));

    expect(scene.steps - before, inInclusiveRange(270, 310));
  });

  testWidgets('the snow stops while the app is hidden or behind another', (
    tester,
  ) async {
    final timers = _SnowTimers();
    await timers.watch(() async {
      _sizeWindow(tester, const Size(1024, 800));
      final container = _container();
      final screen = ValueNotifier<Widget>(const _OneLedge());
      addTearDown(screen.dispose);
      await tester.pumpWidget(
        _app(container, AttentionListener(child: _Shown(screen))),
      );
      final scene = _sceneOf(tester)!;
      await _snowFor(tester, const Duration(seconds: 1));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      await _expectStill(tester, timers, scene, 'behind another window');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      await _expectStill(tester, timers, scene, 'while hidden');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await _expectMovingAgain(tester, scene, 'once shown');

      screen.value = const Stack(
        children: [
          _OneLedge(),
          SwiftieModal(child: Text('Placeholder question')),
        ],
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      await _expectStill(tester, timers, scene, 'behind a dialog');
      screen.value = const _OneLedge();
      await tester.pump();
      await _expectMovingAgain(tester, scene, 'once the dialog closed');

      await _quietFor(tester, AttentionController.awayAfter);
      await tester.pump();
      await _expectStill(tester, timers, scene, 'with nobody there');
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(40, 40));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(const Offset(60, 60));
      await tester.pump();
      await _expectMovingAgain(tester, scene, 'once the mouse moved');
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });
  });

  testWidgets('reduced motion shows one still snowy scene', (tester) async {
    final timers = _SnowTimers();
    await timers.watch(() async {
      _sizeWindow(tester, const Size(1024, 800));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final container = _container();
      addTearDown(container.dispose);
      await tester.pumpWidget(_app(container, const _OneLedge(), host: false));
      final plain = await _picture(tester);
      await tester.pumpWidget(
        _app(container, const _OneLedge(), figures: SnowFigureSize.large),
      );
      final scene = _sceneOf(tester)!;
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final steps = scene.steps;

      expect(scene.flakes.falling, greaterThan(0));
      expect(scene.ground.amount, greaterThan(0));
      expect(scene.ledges.single.bank.amount, greaterThan(0));
      expect(scene.figures.where((figure) => figure.shown == 1), isNotEmpty);
      final first = await _picture(tester);
      var differing = 0;
      for (var i = 0; i < first.pixels.length; i += 4) {
        if (first.pixels[i] != plain.pixels[i]) {
          differing++;
        }
      }
      expect(differing, greaterThan(2000));

      await _expectNoSnowWork(
        tester,
        timers,
        const Duration(seconds: 5),
        'with reduced motion',
      );
      expect(scene.steps, steps);
      final later = await _picture(tester);
      expect(later.pixels, first.pixels);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(800, 140));
      addTearDown(mouse.removePointer);
      await mouse.down(const Offset(800, 140));
      for (var held = 0; held < 30; held++) {
        await tester.pump(_tick);
      }
      expect(scene.grip, isNull);
      await mouse.up();
      await tester.pump();
      await _expectNoSnowWork(
        tester,
        timers,
        const Duration(seconds: 4),
        'after a press with reduced motion',
      );
      expect(scene.steps, steps);
      expect(scene.playerBalls, isEmpty);
    });
  });

  testWidgets('the season ends without disturbing the screen', (tester) async {
    final timers = _SnowTimers();
    await timers.watch(() async {
      _sizeWindow(tester, const Size(1024, 800));
      final container = _container();
      addTearDown(container.dispose);
      Future<void> addThree() async {
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.byType(ElevatedButton));
          await tester.pump();
        }
        await tester.pump(const Duration(seconds: 1));
      }

      await tester.pumpWidget(_app(container, const _Counter(), host: false));
      await addThree();
      final plain = await _picture(tester);

      await tester.pumpWidget(_app(container, const _Counter()));
      await addThree();
      expect(find.text('3'), findsOneWidget);
      expect(_sceneOf(tester), isNotNull);

      expect(timers.running, isNotEmpty);

      _setSeason(container, null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('3'), findsOneWidget);
      expect(_sceneOf(tester), isNull);
      expect((await _picture(tester)).pixels, plain.pixels);
      await tester.pump(const Duration(seconds: 10));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(timers.running, isEmpty);

      _setSeason(container, _winter);
      await tester.pump();
      await _snowFor(tester, const Duration(seconds: 1));
      expect(find.text('3'), findsOneWidget);
      expect(_sceneOf(tester), isNotNull);
    });
  });

  testWidgets(
    'snow turned off and on again falls over the whole window at once',
    (tester) async {
      _sizeWindow(tester, const Size(1024, 800));
      final container = _container();
      addTearDown(container.dispose);
      await tester.pumpWidget(_app(container, const SizedBox.expand()));
      await _snowFor(tester, const Duration(seconds: 1));
      final first = _sceneOf(tester)!;
      expect(first.size, const Size(1024, 800));

      _setSeason(container, null);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(_sceneOf(tester), isNull);

      _setSeason(container, _winter);
      await tester.pump();
      final second = _sceneOf(tester)!;
      expect(identical(second, first), isFalse);
      expect(second.size, const Size(1024, 800));
      expect(second.ground.width, 1024);
      expect(second.flakes.falling, second.flakes.wanted);
      expect(second.flakes.wanted, greaterThan(0));
      final spread = [
        for (final spot in second.flakes.fallingSpots)
          if (spot.y >= 0 && spot.y <= 800) spot,
      ];
      expect(spread.length, greaterThan(second.flakes.falling ~/ 2));

      final before = [for (final spot in second.flakes.fallingSpots) spot.y];
      await _snowFor(tester, const Duration(seconds: 2));
      final after = [for (final spot in second.flakes.fallingSpots) spot.y];
      final moved = [
        for (var i = 0; i < min(before.length, after.length); i++)
          if (after[i] != before[i]) i,
      ];
      expect(moved.length, greaterThan(before.length ~/ 2));
    },
  );

  testWidgets('a shaken window throws the snow up and it keeps falling', (
    tester,
  ) async {
    _sizeWindow(tester, const Size(1024, 800));
    final bounds = StreamController<Rect>.broadcast();
    addTearDown(bounds.close);
    final container = _container(
      extra: [windowBoundsProvider.overrideWithValue(bounds.stream)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container, const _OneLedge()));
    final scene = _sceneOf(tester)!;
    final unsteady = <int>[];
    Future<void> step(Duration by) async {
      await tester.pump(by);
      if (scene.flakes.falling != scene.flakes.wanted) {
        unsteady.add(scene.flakes.falling - scene.flakes.wanted);
      }
    }

    Future<void> tick() => step(_tick);

    expect(scene.flakes.falling, scene.flakes.wanted);
    await step(Duration.zero);
    bounds.add(_home);

    for (var i = 0; i < 60; i++) {
      await tick();
    }
    final before = _settled(scene);
    expect(scene.flakes.loose, 0);

    for (var swing = 0; swing < 8; swing++) {
      final direction = swing.isEven ? -1.0 : 1.0;
      final start = swing == 0 ? 0.0 : -direction * 60;
      for (var part = 1; part <= 4; part++) {
        bounds.add(_home.shift(Offset(start + direction * 30 * part, 0)));
        await step(const Duration(milliseconds: 37));
      }
    }
    await tick();

    expect(scene.flakes.loose, greaterThan(0));
    final shaken = _settled(scene);
    expect(shaken, lessThan(before));

    for (var i = 0; i < 20 * 30; i++) {
      await tick();
    }
    expect(unsteady, isEmpty);
    expect(_settled(scene), greaterThan(shaken));
  });

  testWidgets('resizing or maximising is not a push', (tester) async {
    _sizeWindow(tester, const Size(1024, 800));
    final still = await _windowRun(tester, const [[], [], [], [], [], []]);
    final resized = await _windowRun(tester, [
      for (var i = 1; i <= 5; i++)
        [
          Rect.fromLTWH(200 - 20.0 * i, 120 - 10.0 * i, 1024 + 20.0 * i, 800),
          Rect.fromLTWH(200 - 24.0 * i, 120 - 12.0 * i, 1024 + 24.0 * i, 812),
        ],
      [const Rect.fromLTWH(0, 0, 1728, 1080)],
    ]);

    expect(resized.loose, 0);
    expect(resized.xs, still.xs);
    expect(resized.ys, still.ys);
    expect(resized.ground, still.ground);
    expect(resized.ledge, still.ledge);
  });

  testWidgets('the pointer pushes the snow it passes through', (tester) async {
    _sizeWindow(tester, const Size(1024, 800));
    final container = _container();
    addTearDown(container.dispose);
    await tester.pumpWidget(_app(container, const _OneLedge()));
    final scene = _sceneOf(tester)!;
    await _snowFor(tester, const Duration(seconds: 1));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(5, 5));
    addTearDown(mouse.removePointer);

    final height = scene.size.height;
    final ground = scene.ground;
    final groundBehind = _meanDepth(ground, 240, 460);
    final groundAhead = _deepest(ground, 500, 560);
    await _drag(
      tester,
      mouse,
      Offset(200, height - 4),
      Offset(490, height - 4),
      const Duration(seconds: 3),
    );
    expect(_meanDepth(ground, 240, 460), lessThan(groundBehind));
    expect(_deepest(ground, 490, 560), greaterThan(groundAhead));

    final edge = scene.ledges.single;
    final bank = edge.bank;
    final left = edge.box.left + edge.inset;
    final ledgeBehind = _meanDepth(bank, 20, 220);
    final ledgeAhead = _deepest(bank, 250, 300);
    await _drag(
      tester,
      mouse,
      Offset(left + 4, edge.box.top - 3),
      Offset(left + 240, edge.box.top - 3),
      const Duration(seconds: 3),
    );
    expect(_meanDepth(bank, 20, 220), lessThan(ledgeBehind));
    expect(_deepest(bank, 240, 300), greaterThan(ledgeAhead));

    await mouse.moveTo(const Offset(5, 5));
    await _snowFor(tester, const Duration(seconds: 1));
    final total = _settled(scene) + scene.flakes.looseAmount;
    await _drag(
      tester,
      mouse,
      Offset(2, height - 4),
      Offset(1022, height - 4),
      const Duration(milliseconds: 300),
    );
    final after = _settled(scene) + scene.flakes.looseAmount;
    expect((after - total).abs(), lessThanOrEqualTo(total / 20));
  });
}
