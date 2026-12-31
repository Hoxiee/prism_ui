part of 'null_status.dart';

enum _Arrival { rain, whirl, merge }

enum _Spark { drop, star, wave, plus, ring, petal }

class _Bloom {
  const _Bloom(this.shape, this.variant, this.turn, this.sparks);

  final shapes.RoundedPolygon shape;
  final ({int family, _Arrival motion}) variant;
  _Arrival get arrival => variant.motion;
  final double turn;
  final List<_Spark> sparks;

  static final _last = Expando<({int family, _Arrival motion})>();
  static int _opening = 0;
  static final _random = math.Random();
  static final _soft = [
    shapes.MaterialShapes.cookie4Sided,
    shapes.MaterialShapes.pentagon,
    shapes.MaterialShapes.bun,
    shapes.MaterialShapes.clover4Leaf,
  ];
  static final _floral = [
    shapes.MaterialShapes.cookie7Sided,
    shapes.MaterialShapes.cookie9Sided,
    shapes.MaterialShapes.flower,
    shapes.MaterialShapes.clover8Leaf,
  ];

  static shapes.RoundedPolygon _pick(
    List<shapes.RoundedPolygon> pool,
    shapes.RoundedPolygon signature,
  ) {
    final skip = pool.indexOf(signature);
    if (skip < 0) return pool[_random.nextInt(pool.length)];
    final i = _random.nextInt(pool.length - 1);
    return pool[i < skip ? i : i + 1];
  }

  factory _Bloom.next(Illustration type, {_Bloom? after}) {
    final signature = switch (type) {
      ShapedIllustration(:final shape) => shape,
      Illustration.search => shapes.MaterialShapes.flower,
      Illustration.history => shapes.MaterialShapes.bun,
      _ when type.isError => shapes.MaterialShapes.softBurst,
      _ => shapes.MaterialShapes.cookie12Sided,
    };
    if (type.isError) {
      return _Bloom(signature, (family: 0, motion: _Arrival.rain), 0, const []);
    }
    final glyph = type.glyph;
    final last = after?.variant ?? _last[glyph];
    final family = last == null ? 0 : (last.family + 1) % 3;
    final next = last == null ? _opening++ : last.motion.index + 1;
    final variant = (
      family: family,
      motion: _Arrival.values[next % _Arrival.values.length],
    );
    _last[glyph] = variant;
    final shape = switch (family) {
      0 => signature,
      1 => _pick(_soft, signature),
      _ => _pick(_floral, signature),
    };
    final direction = _random.nextBool() ? 1.0 : -1.0;
    return switch (variant.motion) {
      _Arrival.rain => _Bloom(shape, variant, .1 * direction, const [
        _Spark.plus,
        _Spark.wave,
        _Spark.drop,
        _Spark.petal,
      ]),
      _Arrival.whirl => _Bloom(shape, variant, .38 * direction, const [
        _Spark.star,
        _Spark.drop,
        _Spark.ring,
        _Spark.wave,
      ]),
      _Arrival.merge => _Bloom(shape, variant, .25 * direction, const [
        _Spark.ring,
        _Spark.petal,
        _Spark.plus,
        _Spark.drop,
      ]),
    };
  }
}

class _Ripple {
  static const _count = 64;
  static const _step = math.pi * 2 / _count;
  static final _directions = List.generate(
    _count,
    (i) => Offset.fromDirection(i * _step),
  );
  static final _profiles = Expando<List<double>>();

  // Sample once by arc length. Sharing angular slots lets two unrelated
  // silhouettes flow into one another without folding through a circle.
  static List<double> _profile(shapes.RoundedPolygon shape) {
    const side = 128.0;
    const center = Offset(side / 2, side / 2);
    final metric = shape
        .toPath()
        .transform(Matrix4.diagonal3Values(side, side, 1).storage)
        .computeMetrics()
        .first;
    final start = metric.getTangentForOffset(0)!;
    final origin = start.position - center;
    final first = (origin.direction / _step).round();
    final clockwise = origin.dx * start.vector.dy > origin.dy * start.vector.dx;
    final radii = List<double>.filled(_count, 0);
    var sum = 0.0;
    for (var i = 0; i < _count; i++) {
      final at = metric.getTangentForOffset(metric.length * i / _count)!;
      final r = (at.position - center).distance / side;
      radii[(first + (clockwise ? i : -i)) % _count] = r;
      sum += r;
    }
    final mean = sum / _count;
    for (var i = 0; i < _count; i++) {
      radii[i] = ((radii[i] - mean) * .78).clamp(-.05, .05);
    }
    return radii;
  }

  static List<double> _radii(_Bloom bloom) =>
      _profiles[bloom.shape] ??= _profile(bloom.shape);

  static Path outline(_Bloom? from, _Bloom to, double mix, double pulse) {
    final end = _radii(to);
    final start = from == null ? null : _radii(from);
    final phase =
        lerpDouble(from?.turn ?? to.turn, to.turn, mix)! * 6 + pulse * 2;
    final swell = .017 * (from == null ? mix : 1) + .025 * pulse.abs();
    final path = Path();
    var x = 0.0;
    var y = 0.0;
    for (var i = -1; i <= _count; i++) {
      final j = i % _count;
      final axis = _directions[j];
      final a = start?[j] ?? 0;
      final r =
          .5 + a + (end[j] - a) * mix + swell * math.sin(j * _step * 3 + phase);
      final nextX = .5 + axis.dx * r;
      final nextY = .5 + axis.dy * r;
      if (i == 0) {
        path.moveTo((x + nextX) / 2, (y + nextY) / 2);
      } else if (i > 0) {
        path.quadraticBezierTo(x, y, (x + nextX) / 2, (y + nextY) / 2);
      }
      x = nextX;
      y = nextY;
    }
    return path..close();
  }
}

class _BloomPainter extends CustomPainter {
  _BloomPainter({
    required this.bloom,
    required this.previous,
    required this.touch,
    required this.glyph,
    required this.palette,
    required this.error,
    required this.progress,
  }) : super(repaint: progress);

  final _Bloom bloom;
  final _Bloom? previous;
  final Offset touch;
  final Glyph glyph;
  final _IllustrationPalette palette;
  final bool error;
  final Animation<double> progress;

  static final _errorPaths = Expando<Path>();
  static final _drop = Path()
    ..moveTo(0, -7)
    ..cubicTo(1, -4, 4.5, -1, 4.5, 1)
    ..cubicTo(4.5, 7, -4.5, 7, -4.5, 1)
    ..cubicTo(-4.5, -1, -1, -4, 0, -7);
  static final _star = Path()
    ..moveTo(0, -8)
    ..quadraticBezierTo(1, -1, 8, 0)
    ..quadraticBezierTo(1, 1, 0, 8)
    ..quadraticBezierTo(-1, 1, -8, 0)
    ..quadraticBezierTo(-1, -1, 0, -8);
  static final _wave = Path()
    ..moveTo(-8, 2)
    ..cubicTo(-2, -11, 2, 11, 8, -2);
  static final _plus = Path()
    ..moveTo(-4, 0)
    ..lineTo(4, 0)
    ..moveTo(0, -4)
    ..lineTo(0, 4);
  static final _ring = Path()..addOval(const Rect.fromLTWH(-4, -4, 8, 8));
  static final _petal = shapes.MaterialShapes.clover4Leaf.toPath();

  static double _phase(double t, double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final remix = previous != null;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / (error ? 160 : 176));
    if (error) {
      final ease = Curves.easeOutCubic.transform(t);
      _medallion(
        canvas,
        _errorPaths[bloom.shape] ??= bloom.shape.toPath(),
        remix ? 1 - .045 * math.sin(math.pi * t) : .9 + .1 * ease,
        0,
        0,
        0,
      );
      _mark(canvas, 1, remix ? 1 : ease, 0, Offset.zero);
    } else if (!remix && t < .2) {
      _gather(canvas, t * 5);
    } else {
      _open(canvas, remix ? t : _phase(t, .2, 1));
    }
    canvas.restore();
  }

  void _gather(Canvas canvas, double t) {
    final count = bloom.arrival.index + 1;
    final remaining = 1 - t * t;
    for (var i = 0; i < count; i++) {
      final angle =
          -math.pi / 2 +
          2 * math.pi * i / count +
          (bloom.arrival == _Arrival.whirl ? remaining * 1.5 : 0);
      final point = Offset.fromDirection(angle, 60 * remaining);
      canvas.save();
      canvas.translate(point.dx, point.dy);
      canvas.rotate(angle + math.pi / 2);
      canvas.scale(.95 + t * 1.15);
      canvas.drawPath(
        _drop,
        Paint()..color = i == 0 ? palette.highlight : palette.accent,
      );
      canvas.restore();
    }
  }

  void _open(Canvas canvas, double t) {
    final from = previous;
    final f = _phase(t, 0, .78);
    final travel = 1 - (1 - f) * (1 - f) * (1 - f);
    final pulse = math.sin(math.pi * f);
    final spring = math.sin(2.6 * math.pi * f) * (1 - f);
    final direction = from == null
        ? bloom.turn.sign
        : (touch.dx < 0 ? -1.0 : 1.0);
    final twist =
        switch (bloom.arrival) {
          _Arrival.rain => .26,
          _Arrival.whirl => 1.35,
          _Arrival.merge => .64,
        } *
        direction;
    final amount = _phase(t, 0, .66);
    final mix = amount * amount * (3 - 2 * amount);
    final path = _Ripple.outline(from, bloom, mix, pulse * direction);
    final scale = from == null
        ? .14 + .86 * travel + .21 * spring
        : 1 - .14 * math.sin(2 * math.pi * f) * pulse;
    final turn =
        lerpDouble(from?.turn ?? bloom.turn, bloom.turn, mix)! +
        (from == null ? twist * (1 - travel) : twist * pulse * .75);
    if (f < 1) {
      final origin = from == null ? Offset.zero : touch * (72 * (1 - travel));
      canvas.drawCircle(
        origin,
        9 + travel * 69,
        Paint()
          ..color = palette.highlight.withValues(alpha: .44 * (1 - f))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 - 2 * f,
      );
    }
    _medallion(canvas, path, scale, turn, pulse, spring);
    final reveal = Curves.easeOutBack.transform(_phase(t, .05, .75));
    final shift = from != null
        ? touch * (18 * spring)
        : glyph == Glyphs.search
        ? Offset(-10 * pulse * direction, 6 * spring)
        : Offset(0, 10 * (1 - reveal));
    _mark(
      canvas,
      from == null ? reveal : 1 + .15 * spring,
      from == null
          ? Curves.easeInOut.transform(_phase(t, .15, .73))
          : 1 - pulse,
      -.2 * direction * pulse,
      shift,
    );
    _sparks(canvas, t, twist);
  }

  void _medallion(
    Canvas canvas,
    Path path,
    double scale,
    double turn,
    double pulse,
    double spring,
  ) {
    canvas.save();
    canvas.rotate(turn);
    canvas.scale(scale, scale * (1 - .13 * spring));
    _layer(
      canvas,
      path,
      126 + 9 * pulse,
      -.24 - pulse * .26,
      palette.highlight.withValues(alpha: error ? .14 : .2),
    );
    _layer(canvas, path, error ? 104 : 106, 0, palette.shape);
    _layer(
      canvas,
      path,
      117 + 8 * pulse,
      .14 + pulse * .23 - spring * .15,
      error ? palette.highlight.withValues(alpha: .63) : palette.highlight,
      stroke: true,
    );
    canvas.restore();
  }

  void _layer(
    Canvas canvas,
    Path path,
    double side,
    double turn,
    Color color, {
    bool stroke = false,
  }) {
    final paint = Paint()..color = color;
    if (stroke) {
      paint.style = PaintingStyle.stroke;
      paint.strokeWidth = (error ? 1.15 : 1.9) / side;
    }
    canvas.save();
    canvas.rotate(turn);
    canvas.scale(side);
    canvas.translate(-.5, -.5);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  void _mark(Canvas canvas, double scale, double fill, double turn, Offset at) {
    if (scale <= 0) return;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(turn);
    canvas.scale(scale);
    if (glyph == Glyphs.search && !error) {
      _lens(canvas, fill);
      canvas.restore();
      return;
    }
    final sheet = _sheet;
    if (sheet != null) {
      _stack(canvas, sheet, fill);
    }
    canvas.translate(-32, -32);
    GlyphPainter(
      glyph: glyph,
      fill: sheet == null ? fill : 1,
      color: palette.ink,
    ).paint(canvas, const Size.square(64));
    canvas.restore();
  }

  late final Path? _sheet = _sheetPath();

  Path? _sheetPath() {
    final body = glyph.shapes.firstOrNull;
    if (error || body == null || body.role != GlyphRole.body) return null;
    if (body is! GlyphBox && !(body is GlyphPolyline && body.closed)) {
      return null;
    }
    return glyph.shapes.skip(1).every((s) => s.role == GlyphRole.detail)
        ? body.path
        : null;
  }

  void _lens(Canvas canvas, double fill) {
    const center = Offset(-6, -6);
    final stroke = Paint()
      ..color = palette.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7 + 2 * fill;
    canvas.drawLine(const Offset(8, 8), const Offset(24, 24), stroke);
    canvas.drawCircle(center, 18, stroke..strokeWidth = 6 + fill);
    canvas.drawCircle(center, 14.6, Paint()..color = palette.glint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 8.5),
      math.pi + .1 + .45 * (1 - fill),
      1.35,
      false,
      stroke
        ..color = palette.highlight
        ..strokeWidth = 3.5,
    );
  }

  void _stack(Canvas canvas, Path body, double fill) {
    final fan = 1 - fill;
    canvas.save();
    canvas.translate(-9 - 4 * fan, 1);
    canvas.rotate(-.22 - .2 * fan);
    canvas.scale(2.45);
    canvas.translate(-12, -12);
    canvas.drawPath(body, Paint()..color = palette.highlight);
    canvas.restore();
    canvas.translate(4 + 3 * fan, 1 - 5 * fan);
    canvas.rotate(.085 + .18 * fan);
    canvas.save();
    canvas.scale(64 / Glyph.size);
    canvas.translate(-12, -12);
    final paper = Paint()..color = palette.shape;
    canvas.drawPath(body, paper);
    canvas.drawPath(
      body,
      paper
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 3.3,
    );
    canvas.restore();
  }

  void _sparks(Canvas canvas, double t, double twist) {
    const angles = [-2.65, -.86, .45, 2.38];
    final from = previous;
    for (var i = 0; i < angles.length; i++) {
      final f = _phase(t, .05 + .055 * i, .8 + .065 * i);
      final travel = 1 - (1 - f) * (1 - f) * (1 - f);
      final lift = math.sin(math.pi * f);
      final orbit = from == null
          ? bloom.turn + twist * (1 - travel)
          : lerpDouble(from.turn, bloom.turn, travel)! + twist * lift * .7;
      final old = from != null && f < .3;
      final spark = old ? from.sparks[i] : bloom.sparks[i];
      final scale = old
          ? 1 - f / .3
          : Curves.easeOutBack.transform(_phase(f, from == null ? 0 : .3, 1));
      if (scale <= 0) continue;
      final angle = angles[i] + orbit;
      final diagonal = math.sin(2 * angle);
      final radius = 77 + (5 + 7 * lift) * diagonal * diagonal;
      final at = Offset.fromDirection(
        angle,
        from == null ? radius * travel : radius,
      );
      final color = switch (i) {
        1 => palette.accent,
        3 => palette.spray,
        _ => palette.highlight,
      };
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(orbit);
      canvas.scale(scale * 1.12);
      final paint = Paint()..color = color;
      if (spark == _Spark.petal) {
        canvas.scale(15.0);
        canvas.translate(-.5, -.5);
      } else if (spark == _Spark.wave ||
          spark == _Spark.ring ||
          spark == _Spark.plus) {
        paint.style = PaintingStyle.stroke;
        paint.strokeWidth = 3.4;
        paint.strokeCap = StrokeCap.round;
      }
      final path = switch (spark) {
        _Spark.wave => _wave,
        _Spark.star => _star,
        _Spark.drop => _drop,
        _Spark.plus => _plus,
        _Spark.ring => _ring,
        _Spark.petal => _petal,
      };
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BloomPainter oldDelegate) =>
      oldDelegate.bloom != bloom ||
      oldDelegate.previous != previous ||
      oldDelegate.glyph != glyph ||
      oldDelegate.palette != palette ||
      oldDelegate.progress != progress;
}
