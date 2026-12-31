part of 'shapes.dart';

abstract final class MaterialShapes {
  static const _cornerRound50 = CornerRounding(radius: 0.5);

  static const _negative90Radians = -90 * math.pi / 180;

  static final circle = RoundedPolygon.circle(
    numVertices: 10,
    radius: 0.5,
    centerX: 0.5,
    centerY: 0.5,
  );

  static final cookie6Sided = _customPolygon([
    const _PointNRound(Point(0.723, 0.884), CornerRounding(radius: 0.394)),
    const _PointNRound(Point(0.5, 1.099), CornerRounding(radius: 0.398)),
  ], 6).normalized();

  static final cookie9Sided = RoundedPolygon.star(
    numVerticesPerRadius: 9,
    innerRadius: 0.8,
    rounding: _cornerRound50,
  ).transformed(_rotated(_negative90Radians)).normalized();

  static final cookie12Sided = RoundedPolygon.star(
    numVerticesPerRadius: 12,
    innerRadius: 0.8,
    rounding: _cornerRound50,
  ).transformed(_rotated(_negative90Radians)).normalized();

  static final clover4Leaf = _customPolygon(
    [
      const _PointNRound(Point(0.5, 0.074)),
      const _PointNRound(Point(0.725, -0.099), CornerRounding(radius: 0.476)),
    ],
    4,
    mirroring: true,
  ).normalized();

  static final clamShell = _customPolygon([
    const _PointNRound(Point(0.171, 0.841), CornerRounding(radius: 0.159)),
    const _PointNRound(Point(-0.02, 0.5), CornerRounding(radius: 0.140)),
    const _PointNRound(Point(0.17, 0.159), CornerRounding(radius: 0.159)),
  ], 2).normalized();

  static final pentagon = _customPolygon(
    [
      const _PointNRound(Point(0.5, -0.009), CornerRounding(radius: 0.172)),
      const _PointNRound(Point(1.03, 0.365), CornerRounding(radius: 0.164)),
      const _PointNRound(Point(0.828, 0.97), CornerRounding(radius: 0.169)),
    ],
    1,
    mirroring: true,
  ).normalized();

  static final gem = _customPolygon(
    [
      const _PointNRound(
        Point(0.499, 1.023),
        CornerRounding(radius: 0.241, smoothing: 0.778),
      ),
      const _PointNRound(Point(-0.005, 0.792), CornerRounding(radius: 0.208)),
      const _PointNRound(Point(0.073, 0.258), CornerRounding(radius: 0.228)),
      const _PointNRound(Point(0.433, -0), CornerRounding(radius: 0.491)),
    ],
    1,
    mirroring: true,
  ).normalized();

  static final sunny = RoundedPolygon.star(
    numVerticesPerRadius: 8,
    innerRadius: 0.8,
    rounding: const CornerRounding(radius: 0.15),
  ).normalized();

  static final verySunny = _customPolygon([
    const _PointNRound(Point(0.5, 1.080), CornerRounding(radius: 0.085)),
    const _PointNRound(Point(0.358, 0.843), CornerRounding(radius: 0.085)),
  ], 8).normalized();

  static final cookie4Sided = _customPolygon([
    const _PointNRound(Point(1.237, 1.236), CornerRounding(radius: 0.258)),
    const _PointNRound(Point(0.5, 0.918), CornerRounding(radius: 0.233)),
  ], 4).normalized();

  static final cookie7Sided = RoundedPolygon.star(
    numVerticesPerRadius: 7,
    innerRadius: 0.75,
    rounding: _cornerRound50,
  ).transformed(_rotated(_negative90Radians)).normalized();

  static final clover8Leaf = _customPolygon([
    const _PointNRound(Point(0.5, 0.036)),
    const _PointNRound(Point(0.758, -0.101), CornerRounding(radius: 0.209)),
  ], 8).normalized();

  static final softBurst = _customPolygon([
    const _PointNRound(Point(0.193, 0.277), CornerRounding(radius: 0.053)),
    const _PointNRound(Point(0.176, 0.055), CornerRounding(radius: 0.053)),
  ], 10).normalized();

  static final flower = _customPolygon(
    [
      const _PointNRound(Point(0.370, 0.187)),
      const _PointNRound(Point(0.416, 0.049), CornerRounding(radius: 0.381)),
      const _PointNRound(Point(0.479, 0.001), CornerRounding(radius: 0.095)),
    ],
    8,
    mirroring: true,
  ).normalized();

  static final puffy = _customPolygon(
    [
      const _PointNRound(Point(0.5, 0.053)),
      const _PointNRound(Point(0.545, -0.04), CornerRounding(radius: 0.405)),
      const _PointNRound(Point(0.670, -0.035), CornerRounding(radius: 0.426)),
      const _PointNRound(Point(0.717, 0.066), CornerRounding(radius: 0.574)),
      const _PointNRound(Point(0.722, 0.128)),
      const _PointNRound(Point(0.777, 0.002), CornerRounding(radius: 0.36)),
      const _PointNRound(Point(0.914, 0.149), CornerRounding(radius: 0.66)),
      const _PointNRound(Point(0.926, 0.289), CornerRounding(radius: 0.66)),
      const _PointNRound(Point(0.881, 0.346)),
      const _PointNRound(Point(0.940, 0.344), CornerRounding(radius: 0.126)),
      const _PointNRound(Point(1.003, 0.437), CornerRounding(radius: 0.255)),
    ],
    2,
    mirroring: true,
  ).transformed((x, y) => (x, y * 0.742)).normalized();

  static final puffyDiamond = _customPolygon(
    [
      const _PointNRound(Point(0.87, 0.13), CornerRounding(radius: 0.146)),
      const _PointNRound(Point(0.818, 0.357)),
      const _PointNRound(Point(1, 0.332), CornerRounding(radius: 0.853)),
    ],
    4,
    mirroring: true,
  ).normalized();

  static final bun = _customPolygon(
    [
      const _PointNRound(Point(0.796, 0.5)),
      const _PointNRound(Point(0.853, 0.518), CornerRounding(radius: 1)),
      const _PointNRound(Point(0.992, 0.631), CornerRounding(radius: 1)),
      const _PointNRound(Point(0.968, 1), CornerRounding(radius: 1)),
    ],
    2,
    mirroring: true,
  ).normalized();

  static RoundedPolygon _customPolygon(
    List<_PointNRound> pnr,
    int reps, {
    Point center = const Point(0.5, 0.5),
    bool mirroring = false,
  }) {
    final actualPoints = _doRepeat(pnr, reps, center, mirroring);

    final vertices = List<double>.filled(actualPoints.length * 2, 0);
    final perVertexRounding = List<CornerRounding>.filled(
      actualPoints.length,
      CornerRounding.unrounded,
    );

    for (var i = 0; i < actualPoints.length; i++) {
      final ap = actualPoints[i];
      perVertexRounding[i] = ap.r;

      final j = i * 2;
      vertices[j] = ap.p.x;
      vertices[j + 1] = ap.p.y;
    }

    return RoundedPolygon.fromVertices(
      vertices,
      perVertexRounding: perVertexRounding,
      centerX: center.x,
      centerY: center.y,
    );
  }

  static List<_PointNRound> _doRepeat(
    List<_PointNRound> points,
    int reps,
    Point center,
    bool mirroring,
  ) {
    final result = <_PointNRound>[];

    if (mirroring) {
      final measures = List.generate(points.length, (i) {
        final point = points[i];
        final off = point.p - center;
        return (angle: off.angleRadians, distance: off.getDistance());
      });
      final actualReps = reps * 2;
      final sectionAngle = math.pi * 2 / actualReps;

      for (var r = 0; r < actualReps; r++) {
        for (var index = 0; index < points.length; index++) {
          final i = (r.isEven) ? index : points.length - 1 - index;
          if (i > 0 || r.isEven) {
            final a =
                sectionAngle * r +
                ((r.isEven)
                    ? measures[i].angle
                    : sectionAngle - measures[i].angle + 2 * measures[0].angle);

            final finalPoint =
                Point(math.cos(a), math.sin(a)) * measures[i].distance + center;

            result.add(_PointNRound(finalPoint, points[i].r));
          }
        }
      }
    } else {
      final np = points.length;
      for (var i = 0; i < np * reps; i++) {
        final point = points[i % np].p.rotate(
          (i ~/ np) * 360 / reps,
          center: center,
        );
        result.add(_PointNRound(point, points[i % np].r));
      }
    }

    return result;
  }
}

class _PointNRound {
  const _PointNRound(this.p, [this.r = CornerRounding.unrounded]);

  final Point p;

  final CornerRounding r;
}

PointTransformer _rotated(double radians) {
  final cos = math.cos(radians);
  final sin = math.sin(radians);
  return (x, y) => (cos * x - sin * y, sin * x + cos * y);
}
