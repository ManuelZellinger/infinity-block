import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mapkit_flutter/mapkit_flutter.dart';

import 'liquid_glass.dart';

/// A friend shown on the map.
class MapFriend {
  final String id;
  final String name;
  final String handle;
  final int score;
  final double lat;
  final double lng;
  final Color color;
  final bool live;

  const MapFriend({
    required this.id,
    required this.name,
    required this.handle,
    required this.score,
    required this.lat,
    required this.lng,
    required this.color,
    this.live = false,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.isEmpty
          ? '?'
          : parts.first.substring(0, 1).toUpperCase();
    }
    final a = parts.first.isEmpty ? '?' : parts.first.substring(0, 1);
    final b = parts.last.isEmpty ? '' : parts.last.substring(0, 1);
    return (a + b).toUpperCase();
  }
}

/// Apple Maps of friends' locations.
/// iOS/macOS: real MapKit. Other platforms: Vienna-style fallback map.
class FriendsMap extends StatefulWidget {
  final List<MapFriend> friends;
  final bool isDark;

  const FriendsMap({
    super.key,
    required this.friends,
    this.isDark = false,
  });

  @override
  State<FriendsMap> createState() => _FriendsMapState();
}

class _FriendsMapState extends State<FriendsMap> {
  int? _selected;
  bool _forceFallback = false;

  bool get _supportsMapKit =>
      !_forceFallback &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight.isFinite && constraints.maxHeight > 120
            ? constraints.maxHeight
            : 420.0;
        final w = constraints.maxWidth.isFinite && constraints.maxWidth > 80
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        return SizedBox(
          width: w,
          height: h,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: _supportsMapKit ? _mapKitMap() : _fallbackMap(w, h),
          ),
        );
      },
    );
  }

  Widget _mapKitMap() {
    final friends = widget.friends;
    final annotations = <MKPointAnnotation>{
      for (final f in friends)
        MKPointAnnotation(
          id: MKAnnotationId(f.id),
          coordinate: CLLocationCoordinate2D(
            latitude: f.lat,
            longitude: f.lng,
          ),
          title: f.name,
          subtitle: f.live ? '@${f.handle} · Live' : '@${f.handle}',
          icon: MKAnnotationIcon.marker(
            markerTintColor: f.color,
            systemImage: 'person.fill',
            glyphTintColor: Colors.white,
          ),
        ),
    };

    // Center on average of friends, default Vienna
    double lat = 48.2082;
    double lng = 16.3738;
    if (friends.isNotEmpty) {
      lat = friends.map((f) => f.lat).reduce((a, b) => a + b) / friends.length;
      lng = friends.map((f) => f.lng).reduce((a, b) => a + b) / friends.length;
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: MKMapView(
            initialCamera: MKMapCamera(
              centerCoordinate: CLLocationCoordinate2D(
                latitude: lat,
                longitude: lng,
              ),
              distance: friends.length <= 1 ? 4200 : 9000,
            ),
            preferredConfiguration: const MKStandardMapConfiguration(
              elevationStyle: MKMapElevationStyle.flat,
              emphasisStyle: MKMapEmphasisStyle.muted,
            ),
            annotations: annotations,
            isRotateEnabled: true,
            isPitchEnabled: false,
            showsCompass: true,
            showsScale: true,
            cameraZoomRange: const MKCameraZoomRange(
              minCenterCoordinateDistance: 600,
              maxCenterCoordinateDistance: 80000,
            ),
          ),
        ),
        Positioned(
          top: 14,
          left: 14,
          child: _badge('APPLE MAPS · ${friends.length} FREUNDE'),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: GestureDetector(
            onTap: () => setState(() => _forceFallback = true),
            child: _badge('FALLBACK'),
          ),
        ),
        if (_selected != null &&
            _selected! >= 0 &&
            _selected! < friends.length)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: _friendCard(friends[_selected!]),
          ),
      ],
    );
  }

  Widget _fallbackMap(double w, double h) {
    final friends = widget.friends;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => setState(() => _selected = null),
            child: CustomPaint(
              painter: _ViennaMapPainter(isDark: widget.isDark),
              size: Size(w, h),
            ),
          ),
        ),
        for (var i = 0; i < friends.length; i++)
          _pin(friends[i], i, w, h),
        Positioned(
          top: 14,
          left: 14,
          child: _badge('KARTE · ${friends.length} FREUNDE'),
        ),
        Positioned(
          top: 14,
          right: 14,
          child: _compass(),
        ),
        if (_selected != null &&
            _selected! >= 0 &&
            _selected! < friends.length)
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: _friendCard(friends[_selected!]),
          ),
      ],
    );
  }

  Widget _pin(MapFriend f, int index, double w, double h) {
    final p = _ViennaProjection.project(f.lat, f.lng);
    final selected = _selected == index;
    final size = selected ? 46.0 : 38.0;
    return Positioned(
      left: p.dx * w - size / 2,
      top: p.dy * h - size - 8,
      child: Semantics(
        label: '${f.name}, ${f.handle}',
        button: true,
        child: GestureDetector(
          onTap: () => setState(() => _selected = selected ? null : index),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: f.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.28),
                      blurRadius: selected ? 14 : 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    f.initials,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: selected ? 15 : 12,
                    ),
                  ),
                ),
              ),
              CustomPaint(
                size: const Size(12, 7),
                painter: _PinTailPainter(f.color),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(String text) {
    return LiquidGlass(
      isDark: true,
      radius: 14,
      blur: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      shadow: false,
      tint: const Color(0xFF34C759),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.map_rounded, size: 13, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _compass() {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: widget.isDark ? const Color(0xCC1C1C1E) : Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.navigation_rounded,
            size: 15,
            color: widget.isDark ? Colors.white70 : Colors.black54,
          ),
          Text(
            'N',
            style: TextStyle(
              fontSize: 7,
              fontWeight: FontWeight.w900,
              color: widget.isDark ? Colors.white54 : Colors.black45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _friendCard(MapFriend f) {
    return LiquidGlass(
      isDark: widget.isDark,
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      tint: f.color,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: f.color,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24, width: 2),
            ),
            child: Center(
              child: Text(
                f.initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        f.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.isDark ? Colors.white : Colors.black87,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (f.live) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF34C759),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'LIVE',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '@${f.handle} · ${f.score} Punkte',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.isDark ? Colors.white60 : Colors.black54,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _selected = null),
            icon: Icon(
              Icons.close_rounded,
              size: 20,
              color: widget.isDark ? Colors.white54 : Colors.black45,
            ),
          ),
        ],
      ),
    );
  }
}

class _ViennaProjection {
  static const minLat = 48.19;
  static const maxLat = 48.23;
  static const minLng = 16.34;
  static const maxLng = 16.42;

  static Offset project(double lat, double lng) {
    final x = (lng - minLng) / (maxLng - minLng);
    final y = (maxLat - lat) / (maxLat - minLat);
    return Offset(x.clamp(0.03, 0.97), y.clamp(0.05, 0.95));
  }
}

class _PinTailPainter extends CustomPainter {
  final Color color;
  _PinTailPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _PinTailPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ViennaMapPainter extends CustomPainter {
  final bool isDark;
  _ViennaMapPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final base = isDark ? const Color(0xFF17181C) : const Color(0xFFF7F5EF);
    final block = isDark ? const Color(0xFF23252B) : const Color(0xFFECE8DD);
    final blockAlt = isDark ? const Color(0xFF272930) : const Color(0xFFE7E2D6);
    final blockEdge =
        isDark ? const Color(0xFF2C2F36) : const Color(0xFFDFD9CB);
    final road = isDark ? const Color(0xFF4C525C) : Colors.white;
    final roadCasing =
        isDark ? const Color(0xFF33373F) : const Color(0xFFD9D2C2);
    final park = isDark ? const Color(0xFF2C4A33) : const Color(0xFFCFE8B7);
    final water = isDark ? const Color(0xFF1D5C8C) : const Color(0xFFA9D3F0);
    final waterEdge =
        isDark ? const Color(0xFF174B73) : const Color(0xFF8FC6EC);
    final label = isDark ? const Color(0xFFA8A8AE) : const Color(0xFF8D887C);

    canvas.drawRect(Offset.zero & size, Paint()..color = base);

    final cols = 11;
    final rows = 17;
    final gap = math.max(2.0, size.width * 0.007);
    final bw = (size.width - gap * (cols + 1)) / cols;
    final bh = (size.height - gap * (rows + 1)) / rows;
    final blockPaint = Paint()..color = block;
    final edgePaint = Paint()
      ..color = blockEdge
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final rect = Rect.fromLTWH(
          gap + c * (bw + gap),
          gap + r * (bh + gap),
          bw,
          bh,
        );
        final rr = RRect.fromRectAndRadius(rect, const Radius.circular(2.5));
        canvas.drawRRect(
            rr, (r + c) % 3 == 0 ? (Paint()..color = blockAlt) : blockPaint);
        canvas.drawRRect(rr, edgePaint);
      }
    }

    void parkRect(double l, double t, double r, double b) {
      final rect = Rect.fromLTRB(
        size.width * l,
        size.height * t,
        size.width * r,
        size.height * b,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(14)),
        Paint()..color = park,
      );
    }

    parkRect(0.18, 0.30, 0.30, 0.42);
    parkRect(0.54, 0.55, 0.70, 0.68);
    parkRect(0.72, 0.17, 0.98, 0.45);
    parkRect(0.30, 0.72, 0.38, 0.80);

    final canal = Path()
      ..moveTo(size.width * 0.52, -10)
      ..cubicTo(
        size.width * 0.54,
        size.height * 0.22,
        size.width * 0.60,
        size.height * 0.30,
        size.width * 0.64,
        size.height * 0.48,
      )
      ..cubicTo(
        size.width * 0.68,
        size.height * 0.66,
        size.width * 0.78,
        size.height * 0.82,
        size.width * 0.84,
        size.height + 10,
      );
    canvas.drawPath(
      canal,
      Paint()
        ..color = waterEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(14.0, size.width * 0.034)
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      canal,
      Paint()
        ..color = water
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(10.0, size.width * 0.026)
        ..strokeCap = StrokeCap.round,
    );

    final ring = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        size.width * 0.26,
        size.height * 0.33,
        size.width * 0.56,
        size.height * 0.62,
      ),
      const Radius.circular(40),
    );
    canvas.drawRRect(
      ring,
      Paint()
        ..color = roadCasing
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(9.0, size.width * 0.022),
    );
    canvas.drawRRect(
      ring,
      Paint()
        ..color = road
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(6.0, size.width * 0.016),
    );

    final avenue = Path()
      ..moveTo(-10, size.height * 0.80)
      ..lineTo(size.width * 0.68, size.height * 0.18);
    canvas.drawPath(
      avenue,
      Paint()
        ..color = roadCasing
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(8.0, size.width * 0.02),
    );
    canvas.drawPath(
      avenue,
      Paint()
        ..color = road
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(5.0, size.width * 0.013),
    );

    void text(String s, double nx, double ny, double sizePx,
        {Color? color,
        FontWeight weight = FontWeight.w700,
        double spacing = 0.4}) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            color: color ?? label,
            fontSize: sizePx,
            fontWeight: weight,
            letterSpacing: spacing,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(size.width * nx, size.height * ny));
    }

    text('WIEN', 0.05, 0.05, math.max(14.0, size.width * 0.034),
        color: label.withOpacity(0.75),
        weight: FontWeight.w900,
        spacing: 2.5);
    text('Innere Stadt', 0.33, 0.52, math.max(9.0, size.width * 0.018));
    text('Ringstraße', 0.33, 0.35, math.max(8.0, size.width * 0.015),
        spacing: 0.8);
    text('Prater', 0.80, 0.29, math.max(9.0, size.width * 0.018));
    text('Donaukanal', 0.63, 0.52, math.max(8.0, size.width * 0.015),
        spacing: 0.8);
  }

  @override
  bool shouldRepaint(covariant _ViennaMapPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
