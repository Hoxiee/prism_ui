import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/shapes/shapes.dart' as shapes;
import 'package:prism_ui/context.dart';
import 'package:prism_ui/deferred_push.dart';
import 'package:prism_ui/fade_box.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/inherited.dart';
import 'package:prism_ui/l10n.dart';
import 'package:prism_ui/loading.dart';
import 'package:prism_ui/metrics.dart';
import 'package:prism_ui/sheet_navigator.dart';
import 'package:prism_ui/route_motion_hold.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/theme_data.dart';
import 'package:prism_ui/typography.dart';

/// A glyph and its color role, independent of the host's page model.
abstract interface class Illustration {
  static const Illustration search = _SearchIllustration();
  static const Illustration history = _HistoryIllustration();
  static const Illustration error = _ErrorIllustration();

  Glyph get glyph;

  /// Whether it is drawn in the error colors.
  bool get isError;
}

abstract interface class ShapedIllustration implements Illustration {
  shapes.RoundedPolygon get shape;
}

class _SearchIllustration implements Illustration {
  const _SearchIllustration();

  @override
  Glyph get glyph => Glyphs.search;

  @override
  bool get isError => false;
}

class _HistoryIllustration implements Illustration {
  const _HistoryIllustration();

  static const _clock = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphPolyline([
      GlyphVertex(12, 7.2),
      GlyphVertex(12, 12, 0.6),
      GlyphVertex(15.2, 14),
    ], role: GlyphRole.detail),
  ]);

  @override
  Glyph get glyph => _clock;

  @override
  bool get isError => false;
}

class _ErrorIllustration implements Illustration {
  const _ErrorIllustration();

  static const _alert = Glyph([
    GlyphCircle(12, 12, 8.8),
    GlyphPolyline([
      GlyphVertex(12, 7.3),
      GlyphVertex(12, 12.2),
    ], role: GlyphRole.detail),
    GlyphCircle(12, 16.5, 1.4, role: GlyphRole.detail, solid: true),
  ]);

  @override
  Glyph get glyph => _alert;

  @override
  bool get isError => true;
}

enum FirstLoadPhase { waiting, loading, loaded }

/// Follows a first load. A pushed page holds its push for it ([ArrivalHold])
/// and moves in with what is loaded within [arrivalHoldLimit]. Past that it
/// shows the loading state, and the content only once the route has settled.
class FirstLoadBuilder extends StatefulWidget {
  final bool isLoading;
  final Widget Function(BuildContext context, FirstLoadPhase phase) builder;

  const FirstLoadBuilder({
    super.key,
    required this.isLoading,
    required this.builder,
  });

  @override
  State<FirstLoadBuilder> createState() => _FirstLoadBuilderState();
}

class _FirstLoadBuilderState extends State<FirstLoadBuilder> {
  late var _phase = widget.isLoading
      ? FirstLoadPhase.waiting
      : FirstLoadPhase.loaded;
  var _started = false;
  Timer? _limit;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (_phase == FirstLoadPhase.loaded) {
      return;
    }
    if (!isRouteArriving(context) &&
        routesCarrying(context).every((route) => route.isFirst)) {
      _phase = FirstLoadPhase.loading;
      return;
    }
    // The push counts its hold from the end of this frame too.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _phase == FirstLoadPhase.waiting) {
        _limit = Timer(
          arrivalHoldLimit,
          () => setState(() => _phase = FirstLoadPhase.loading),
        );
      }
    });
  }

  @override
  void didUpdateWidget(FirstLoadBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canReveal) {
      return;
    }
    if (_phase == FirstLoadPhase.loading && _isMoving) {
      unawaited(_revealOnceSettled());
      return;
    }
    _limit?.cancel();
    _phase = FirstLoadPhase.loaded;
  }

  bool get _canReveal =>
      !widget.isLoading &&
      _phase != FirstLoadPhase.loaded &&
      !_isLeaving(routesCarrying(context));

  bool get _isMoving =>
      !context.disableAnimations &&
      !(PageSwitchScope.of(context)?.value ?? false) &&
      isRouteMoving(context);

  Future<void> _revealOnceSettled() async {
    await whenRouteSettled(context);
    if (mounted && _canReveal) {
      setState(() => _phase = FirstLoadPhase.loaded);
    }
  }

  @override
  void dispose() {
    _limit?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ArrivalHold(
    ready: _phase == FirstLoadPhase.loaded,
    child: widget.builder(context, _phase),
  );
}

/// Shows a first load as [FirstLoadBuilder] has it, then its content or what
/// stands in for none.
class NullStatusSwitcher extends StatefulWidget {
  final bool isLoading;
  final bool isEmpty;
  final bool isSearching;
  final Widget? loadingStatus;
  final NullStatus? nullStatus;
  final Widget child;

  const NullStatusSwitcher({
    super.key,
    this.isLoading = false,
    this.isEmpty = false,
    this.isSearching = false,
    this.loadingStatus,
    this.nullStatus,
    required this.child,
  }) : assert(!isEmpty || nullStatus != null);

  @override
  State<NullStatusSwitcher> createState() => _NullStatusSwitcherState();
}

class _NullStatusSwitcherState extends State<NullStatusSwitcher> {
  static const _exitDuration = Duration(milliseconds: 150);

  // A caller may drop its status once loaded; the one shown leaves as it came.
  late var _loadingStatus = widget.loadingStatus;

  @override
  void didUpdateWidget(covariant NullStatusSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadingStatus = widget.loadingStatus ?? _loadingStatus;
  }

  @override
  Widget build(BuildContext context) =>
      FirstLoadBuilder(isLoading: widget.isLoading, builder: _buildPhase);

  Widget _buildPhase(BuildContext context, FirstLoadPhase phase) {
    final slot = switch ((phase, widget.isEmpty, widget.isSearching)) {
      (FirstLoadPhase.waiting, _, _) => _NullStatusSlot.waiting,
      (FirstLoadPhase.loading, _, _) => _NullStatusSlot.loading,
      (_, true, true) => _NullStatusSlot.noResults,
      (_, true, false) => _NullStatusSlot.empty,
      (_, false, _) => _NullStatusSlot.content,
    };
    final isHeld = isRouteHeld(context);
    return AnimatedSwitcher(
      duration: isHeld ? Duration.zero : context.motionDuration(commonDuration),
      reverseDuration: isHeld
          ? Duration.zero
          : context.motionDuration(_exitDuration),
      switchInCurve: Easing.emphasizedDecelerate,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (currentChild, previousChildren) => Align(
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: currentChild?.key == const ValueKey(_NullStatusSlot.content)
              ? <Widget>[currentChild!, ...previousChildren]
              : <Widget>[...previousChildren, ?currentChild],
        ),
      ),
      transitionBuilder: (child, animation) => switch (child.key) {
        const ValueKey(_NullStatusSlot.content) => _SurfaceVeil(
          animation: animation,
          child: child,
        ),
        const ValueKey(_NullStatusSlot.loading) when _loadingStatus == null =>
          ActivityPresence(animation: animation, child: child),
        _ => ActivityPresence(
          animation: animation,
          child: FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: animation.drive(Tween(begin: 0.92, end: 1.0)),
              child: child,
            ),
          ),
        ),
      },
      child: KeyedSubtree(
        key: ValueKey(slot),
        child: switch (slot) {
          _NullStatusSlot.waiting => const SizedBox.shrink(),
          _NullStatusSlot.loading =>
            _loadingStatus ?? const Center(child: ActivityIndicator.page()),
          _NullStatusSlot.noResults => NullStatus(
            label: UiLocalizations.of(context).noSearchResults,
            illustration: Illustration.search,
          ),
          _NullStatusSlot.empty => widget.nullStatus!,
          _NullStatusSlot.content => widget.child,
        },
      ),
    );
  }
}

bool _isLeaving(Iterable<ModalRoute<Object?>> routes) => routes.any(
  (route) =>
      !route.isActive ||
      (!route.isCurrent &&
          switch (route.animation?.status) {
            AnimationStatus.reverse || AnimationStatus.dismissed => true,
            _ => false,
          }),
);

class _SurfaceVeil extends StatelessWidget {
  const _SurfaceVeil({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = SurfaceScope.of(context).colorOf(context.colorScheme);
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        IgnorePointer(
          child: AnimatedBuilder(
            animation: animation,
            builder: (_, _) => animation.value >= 1
                ? const SizedBox.shrink()
                : ColoredBox(
                    color: color.withValues(alpha: 1 - animation.value),
                  ),
          ),
        ),
      ],
    );
  }
}

enum _NullStatusSlot { waiting, loading, empty, noResults, content }

class NullStatus extends StatefulWidget {
  final String? label;
  final String? description;
  final Widget? action;
  final Illustration illustration;

  const NullStatus({
    super.key,
    this.label,
    this.description,
    this.action,
    required this.illustration,
  });

  @override
  State<NullStatus> createState() => _NullStatusState();
}

class _NullStatusState extends State<NullStatus> {
  late final ScrollController _controller;

  @override
  void initState() {
    super.initState();
    _controller = sheetScrollController(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final NullStatus(:label, :description, :action, :illustration) = widget;
    final colorScheme = context.colorScheme;
    final compact = MediaQuery.sizeOf(context).height < _compactHeight;
    return Align(
      child: SingleChildScrollView(
        controller: _controller,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _EnterItem(
                child: EmptyIllustration(
                  type: illustration,
                  dimension: EmptyIllustration.dimensionOf(context),
                ),
              ),
              if (label != null) ...[
                SizedBox(height: compact ? 12 : 16),
                _EnterItem(
                  delay: _staggerStep,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.headline
                        .of(context)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                ),
              ],
              if (description != null) ...[
                const SizedBox(height: 8),
                _EnterItem(
                  delay: _staggerStep * 2,
                  child: Text(
                    description,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.subheadline
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: 24),
                _EnterItem(
                  delay: _staggerStep * (description != null ? 3 : 2),
                  child: action,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

const _compactHeight = 560.0;
const _staggerStep = Duration(milliseconds: 60);
const _enterRise = 12.0;

bool _skipsEntrance(BuildContext context) =>
    context.disableAnimations || isRouteArriving(context);

class _EnterItem extends StatefulWidget {
  final Duration delay;
  final Widget child;

  const _EnterItem({this.delay = Duration.zero, required this.child});

  @override
  State<_EnterItem> createState() => _EnterItemState();
}

class _EnterItemState extends State<_EnterItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool? _skipped;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: commonDuration + widget.delay,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_skipped != null) {
      return;
    }
    _skipped = _skipsEntrance(context);
    if (!_skipped!) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skipped = _skipped;
    if (skipped == null || skipped) {
      return widget.child;
    }
    final total = commonDuration + widget.delay;
    final start = widget.delay.inMicroseconds / total.inMicroseconds;
    final animation = start == 0
        ? _controller.view
        : _controller.drive(CurveTween(curve: Interval(start, 1)));
    return FadeSlideEnterTransition(
      animation: animation,
      distance: _enterRise,
      child: widget.child,
    );
  }
}

class EmptyIllustration extends StatefulWidget {
  final Illustration type;
  final double dimension;

  const EmptyIllustration({
    super.key,
    required this.type,
    required this.dimension,
  });

  static double dimensionOf(BuildContext context) =>
      MediaQuery.sizeOf(context).height < _compactHeight ? 120 : 160;

  @override
  State<EmptyIllustration> createState() => _EmptyIllustrationState();
}

class _EmptyIllustrationState extends State<EmptyIllustration>
    with SingleTickerProviderStateMixin {
  static final _random = math.Random();

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );
  final _entrance = _Entrance.values[_random.nextInt(_Entrance.values.length)];
  bool? _wasVisible;
  Animation<double>? _routeAnimation;
  bool _pendingEntrance = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRouteAnimation();
    // Kept-alive tabs can be hidden without muting tickers.
    final visible =
        TickerMode.valuesOf(context).enabled &&
        PageActivityScope.isActiveOf(context);
    final becameVisible = visible && !(_wasVisible ?? false);
    _wasVisible = visible;
    if (becameVisible) {
      _requestEntrance();
    }
  }

  // A push carries the text in; start the glyph once the page lands.
  void _requestEntrance() {
    if (context.disableAnimations) {
      _pendingEntrance = false;
      _controller.value = 1;
      return;
    }
    final route = ModalRoute.of(context);
    final entering =
        route != null &&
        (route.offstage || (route.animation?.isAnimating ?? false));
    if (entering) {
      _pendingEntrance = true;
      _controller.value = 0;
      return;
    }
    _pendingEntrance = false;
    _controller.forward(from: 0);
  }

  void _syncRouteAnimation() {
    final animation = ModalRoute.of(context)?.animation;
    if (identical(animation, _routeAnimation)) {
      return;
    }
    _routeAnimation?.removeStatusListener(_handleRouteStatus);
    _routeAnimation = animation;
    _routeAnimation?.addStatusListener(_handleRouteStatus);
  }

  void _handleRouteStatus(AnimationStatus status) {
    if (_pendingEntrance && status == AnimationStatus.completed) {
      _pendingEntrance = false;
      _controller.forward(from: 0);
    }
  }

  void _replay() {
    if (context.disableAnimations) {
      return;
    }
    _pendingEntrance = false;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_handleRouteStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    final colorScheme = context.colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _replay,
      child: RepaintBoundary(
        child: CustomPaint(
          key: ValueKey(type),
          painter: _IllustrationPainter(
            shape: switch (type) {
              ShapedIllustration(:final shape) => shape,
              Illustration.search => shapes.MaterialShapes.flower,
              Illustration.history => shapes.MaterialShapes.bun,
              _ when type.isError => shapes.MaterialShapes.softBurst,
              _ => shapes.MaterialShapes.cookie12Sided,
            },
            glyph: type.glyph,
            palette: type.isError
                ? _IllustrationPalette.error(colorScheme)
                : _IllustrationPalette(colorScheme),
            entrance: _entrance,
            progress: _controller,
          ),
          child: SizedBox.square(dimension: widget.dimension),
        ),
      ),
    );
  }
}

class _IllustrationPalette {
  final Color shape;
  final Color ink;
  final Color highlight;
  final Color accent;
  final Color accentContainer;

  _IllustrationPalette(ColorScheme colorScheme)
    : shape = colorScheme.primaryContainer,
      ink = colorScheme.onPrimaryContainer,
      highlight = colorScheme.primary,
      accent = colorScheme.tertiary,
      accentContainer = colorScheme.tertiaryContainer;

  _IllustrationPalette.error(ColorScheme colorScheme)
    : shape = colorScheme.errorContainer,
      ink = colorScheme.onErrorContainer,
      highlight = colorScheme.error,
      accent = colorScheme.error,
      accentContainer = colorScheme.errorContainer;

  @override
  bool operator ==(Object other) =>
      other is _IllustrationPalette &&
      other.shape == shape &&
      other.ink == ink &&
      other.highlight == highlight &&
      other.accent == accent &&
      other.accentContainer == accentContainer;

  @override
  int get hashCode =>
      Object.hash(shape, ink, highlight, accent, accentContainer);
}

/// Every choreography must land on the same final frame, since a skipped
/// entrance paints that frame directly.
enum _Entrance { spin, morph, orbit }

enum _Accent { blob, dot, ring }

typedef _ShapePose = ({double scale, double turn, double morph, double alpha});
typedef _GlyphPose = ({double scale, double rise, double fill, double alpha});
typedef _AccentPose = ({double scale, double drift, double orbit, double turn});

class _IllustrationPainter extends CustomPainter {
  static const _shapeExtent = 0.72;
  static const _haloExtent = 0.84;
  static const _glyphExtent = 0.4;
  static const _accents = [
    (_Accent.blob, Offset(-0.32, 0.3), 0.14),
    (_Accent.dot, Offset(-0.4, -0.18), 0.05),
    (_Accent.ring, Offset(0.42, 0.15), 0.075),
  ];
  static final _paths = Expando<Path>();
  static final _morphs = Expando<shapes.Morph>();

  final shapes.RoundedPolygon shape;
  final Glyph glyph;
  final _IllustrationPalette palette;
  final _Entrance entrance;
  final Animation<double> progress;

  _IllustrationPainter({
    required this.shape,
    required this.glyph,
    required this.palette,
    required this.entrance,
    required this.progress,
  }) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final side = size.shortestSide;
    final center = size.center(Offset.zero);
    final (halo, body, mark) = _poseAt(t);

    _paintShape(
      canvas,
      halo,
      center,
      side * _haloExtent,
      palette.highlight.withValues(
        alpha: palette.highlight.a * 0.14 * halo.alpha,
      ),
    );
    _paintShape(canvas, body, center, side * _shapeExtent, palette.shape);
    if (mark.scale > 0) {
      _paintGlyph(
        canvas,
        glyph,
        center + Offset(0, side * mark.rise),
        side * _glyphExtent * mark.scale,
        mark.fill,
        palette.ink.withValues(alpha: palette.ink.a * mark.alpha),
      );
    }

    for (final (index, (accent, offset, extent)) in _accents.indexed) {
      final pose = _accentAt(t, index);
      if (pose.scale <= 0) {
        continue;
      }
      final at =
          center +
          Offset.fromDirection(offset.direction + pose.orbit, offset.distance) *
              side *
              pose.drift;
      final diameter = side * extent * pose.scale;
      switch (accent) {
        case _Accent.blob:
          _paintPath(
            canvas,
            _paths[shapes.MaterialShapes.cookie4Sided] ??= shapes
                .MaterialShapes
                .cookie4Sided
                .toPath(),
            at,
            diameter,
            math.pi / 12 + pose.turn,
            palette.accentContainer,
          );
        case _Accent.dot:
          canvas.drawCircle(at, diameter / 2, Paint()..color = palette.accent);
        case _Accent.ring:
          final width = diameter * 0.28;
          canvas.drawCircle(
            at,
            (diameter - width) / 2,
            Paint()
              ..color = palette.highlight
              ..style = PaintingStyle.stroke
              ..strokeWidth = width,
          );
      }
    }
  }

  (_ShapePose, _ShapePose, _GlyphPose) _poseAt(double t) {
    switch (entrance) {
      case _Entrance.spin:
        _ShapePose spun(double settle) => (
          scale: lerpDouble(0.6, 1, settle)!,
          turn: -math.pi / 3 * (1 - settle),
          morph: 1,
          alpha: 1,
        );
        return (
          spun(_phase(t, 0.08, 0.75, Curves.easeOutBack)),
          spun(_phase(t, 0, 0.65, Curves.easeOutBack)),
          (
            scale:
                lerpDouble(0.5, 1, _phase(t, 0.1, 0.55, Curves.easeOutBack))! +
                math.sin(math.pi * _phase(t, 0.55, 0.85)) * 0.08,
            rise: 0,
            fill: _phase(t, 0.2, 0.6, Curves.easeInOutCubic),
            alpha: _phase(t, 0.1, 0.3),
          ),
        );
      case _Entrance.morph:
        _ShapePose morphed(double begin, double end) {
          final morph = _phase(t, begin, end, Curves.easeInOutCubic);
          return (
            scale: lerpDouble(
              0.5,
              1,
              _phase(t, begin, begin + 0.5, Curves.easeOutBack),
            )!,
            turn: math.pi / 2 * (1 - morph),
            morph: morph,
            alpha: 1,
          );
        }
        final rise = _phase(t, 0.2, 0.6, Curves.easeOutBack);
        return (
          morphed(0.15, 0.8),
          morphed(0.05, 0.65),
          (
            scale: lerpDouble(0.8, 1, rise)!,
            rise: 0.14 * (1 - rise),
            fill: _phase(t, 0.3, 0.7, Curves.easeInOutCubic),
            alpha: _phase(t, 0.2, 0.35),
          ),
        );
      case _Entrance.orbit:
        final ripple = _phase(t, 0.2, 0.75, Curves.easeOutCubic);
        return (
          (
            scale: lerpDouble(_shapeExtent / _haloExtent, 1, ripple)!,
            turn: 0,
            morph: 1,
            alpha: ripple,
          ),
          (
            scale: lerpDouble(
              0.3,
              1,
              _phase(t, 0, 0.6, const ElasticOutCurve(0.6)),
            )!,
            turn: 0,
            morph: 1,
            alpha: 1,
          ),
          (
            scale: _phase(t, 0.15, 0.7, const ElasticOutCurve(0.5)),
            rise: 0,
            fill: _phase(t, 0.3, 0.7, Curves.easeInOutCubic),
            alpha: _phase(t, 0.15, 0.25),
          ),
        );
    }
  }

  _AccentPose _accentAt(double t, int index) {
    switch (entrance) {
      case _Entrance.spin:
        final begin = 0.4 + index * 0.08;
        final enter = _phase(t, begin, begin + 0.35, Curves.easeOutBack);
        return (
          scale: enter,
          drift: lerpDouble(0.7, 1, enter)!,
          orbit: 0,
          turn: -math.pi / 4 * (1 - enter),
        );
      case _Entrance.morph:
        final begin = 0.45 + (_accents.length - 1 - index) * 0.07;
        final enter = _phase(t, begin, begin + 0.3, Curves.easeOutBack);
        return (
          scale: enter,
          drift: 1,
          orbit: 0,
          turn: -math.pi / 2 * (1 - enter),
        );
      case _Entrance.orbit:
        final begin = 0.3 + index * 0.1;
        final travel = _phase(t, begin, begin + 0.4, Curves.easeOutCubic);
        return (
          scale: _phase(t, begin, begin + 0.3, Curves.easeOutBack),
          drift: lerpDouble(0.55, 1, travel)!,
          orbit: -math.pi * 0.7 * (1 - travel),
          turn: -math.pi / 2 * (1 - travel),
        );
    }
  }

  static double _phase(
    double t,
    double begin,
    double end, [
    Curve curve = Curves.linear,
  ]) => curve.transform(((t - begin) / (end - begin)).clamp(0.0, 1.0));

  void _paintShape(
    Canvas canvas,
    _ShapePose pose,
    Offset center,
    double extent,
    Color color,
  ) {
    final path = pose.morph >= 1
        ? _paths[shape] ??= shape.toPath()
        : (_morphs[shape] ??= shapes.Morph(
            shapes.MaterialShapes.circle,
            shape,
          )).toPath(progress: pose.morph);
    _paintPath(canvas, path, center, extent * pose.scale, pose.turn, color);
  }

  void _paintPath(
    Canvas canvas,
    Path path,
    Offset center,
    double extent,
    double rotation,
    Color color,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.scale(extent);
    canvas.translate(-0.5, -0.5);
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  void _paintGlyph(
    Canvas canvas,
    Glyph glyph,
    Offset center,
    double extent,
    double fill,
    Color color,
  ) {
    canvas.save();
    canvas.translate(center.dx - extent / 2, center.dy - extent / 2);
    GlyphPainter(
      glyph: glyph,
      fill: fill,
      color: color,
    ).paint(canvas, Size.square(extent));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IllustrationPainter oldDelegate) =>
      oldDelegate.shape != shape ||
      oldDelegate.glyph != glyph ||
      oldDelegate.palette != palette ||
      oldDelegate.entrance != entrance ||
      oldDelegate.progress != progress;
}
