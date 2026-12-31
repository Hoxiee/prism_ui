import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';
import 'package:prism_ui/shapes/shapes.dart' as shapes;
import 'package:prism_ui/color.dart' show GlyphTone;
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

part 'rain_bloom.dart';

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
  static const _arrival = Duration(milliseconds: 850);
  static const _remix = Duration(milliseconds: 600);
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _arrival,
    value: 1,
  );
  late _Bloom _bloom;
  _Bloom? _previous;
  bool _visible = false;
  bool _seen = false;
  Offset? _queuedTap;
  Offset _touch = Offset.zero;
  Animation<double>? _routeAnimation;
  bool _pendingEntrance = false;

  @override
  void initState() {
    super.initState();
    _bloom = _Bloom.next(widget.type);
    _controller.addStatusListener(_onMotion);
  }

  @override
  void didUpdateWidget(EmptyIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.type != widget.type) {
      _bloom = _Bloom.next(widget.type);
      _seen = _visible;
      _previous = null;
      if (_visible) _requestEntrance();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncRouteAnimation();
    // Kept-alive tabs can be hidden without muting tickers.
    final visible =
        TickerMode.valuesOf(context).enabled &&
        PageActivityScope.isActiveOf(context);
    if (visible && !_visible) {
      if (_seen && !context.disableAnimations) {
        _bloom = _Bloom.next(widget.type, after: _bloom);
      }
      _seen = true;
      _previous = null;
      _requestEntrance();
    } else if (!visible || context.disableAnimations) {
      _settle();
    }
    _visible = visible;
  }

  void _settle() {
    _queuedTap = null;
    _pendingEntrance = false;
    if (!_controller.isCompleted) _controller.value = 1;
  }

  // A push carries the text in; start the glyph once the page lands.
  void _requestEntrance() {
    _queuedTap = null;
    _controller.duration = _arrival;
    if (context.disableAnimations) {
      _settle();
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

  void _onMotion(AnimationStatus status) {
    if (status == AnimationStatus.completed && _queuedTap != null) {
      _remixAt(_queuedTap!);
    }
  }

  void _replay(TapUpDetails details) {
    if (!_visible || _pendingEntrance || context.disableAnimations) return;
    final touch =
        details.localPosition / widget.dimension - const Offset(.5, .5);
    if (_controller.isAnimating) {
      _queuedTap = touch;
      return;
    }
    _remixAt(touch);
  }

  void _remixAt(Offset touch) {
    setState(() {
      _queuedTap = null;
      _touch = touch;
      _previous = _bloom;
      _bloom = _Bloom.next(widget.type, after: _bloom);
    });
    _controller
      ..duration = _remix
      ..forward(from: 0);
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
      onTapUp: context.disableAnimations ? null : _replay,
      child: RepaintBoundary(
        child: CustomPaint(
          key: ValueKey(type),
          painter: _BloomPainter(
            bloom: _bloom,
            previous: _previous,
            touch: _touch,
            glyph: type.glyph,
            palette: type.isError
                ? _IllustrationPalette.error(colorScheme)
                : _IllustrationPalette(colorScheme),
            error: type.isError,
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
  final Color glint;
  final Color spray;

  _IllustrationPalette(ColorScheme colorScheme)
    : shape = Color.lerp(
        colorScheme.primaryContainer,
        colorScheme.primary,
        colorScheme.brightness == Brightness.dark ? .045 : .13,
      )!,
      ink = colorScheme.onPrimaryContainer,
      highlight = Color.lerp(
        colorScheme.primary,
        colorScheme.brightness == Brightness.dark
            ? colorScheme.onPrimaryContainer
            : colorScheme.primaryContainer,
        colorScheme.brightness == Brightness.dark ? .52 : .24,
      )!,
      accent = colorScheme.tertiary,
      glint = colorScheme.surfaceContainerLowest,
      spray = Color.lerp(
        colorScheme.glyphFills.of(GlyphTone.settings).$1,
        colorScheme.brightness == Brightness.dark
            ? colorScheme.onPrimaryContainer
            : colorScheme.surface,
        .38,
      )!;

  _IllustrationPalette.error(ColorScheme colorScheme)
    : shape = colorScheme.errorContainer,
      ink = colorScheme.onErrorContainer,
      highlight = colorScheme.error,
      accent = colorScheme.error,
      glint = colorScheme.surfaceContainerLowest,
      spray = colorScheme.errorContainer;

  @override
  bool operator ==(Object other) =>
      other is _IllustrationPalette &&
      other.shape == shape &&
      other.ink == ink &&
      other.highlight == highlight &&
      other.accent == accent &&
      other.glint == glint &&
      other.spray == spray;

  @override
  int get hashCode => Object.hash(shape, ink, highlight, accent, glint, spray);
}
