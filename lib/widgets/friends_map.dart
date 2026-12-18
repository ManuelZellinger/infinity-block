import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mapkit_flutter/mapkit_flutter.dart';

import 'liquid_glass.dart';

/// Freund auf der Karte.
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

/// Freunde-Karte mit echtem Apple MapKit (kein API-Key nötig).
/// Standort: showsUserLocation nach Apple Setup-Doku von mapkit_flutter.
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
  bool _mapKitFailed = false;

  bool get _useMapKit =>
      !_forceFallback &&
      !_mapKitFailed &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight.isFinite && constraints.maxHeight > 80
            ? constraints.maxHeight
            : 420.0;
        final w = constraints.maxWidth.isFinite && constraints.maxWidth > 40
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        return SizedBox(
          width: w,
          height: h,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _useMapKit ? _safeMapKit(w, h) : _fallbackMap(w, h),
          ),
        );
      },
    );
  }

  Widget _safeMapKit(double w, double h) {
    try {
      return _mapKitMap();
    } catch (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _mapKitFailed = true);
      });
      return _fallbackMap(w, h);
    }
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

    // Linz / Österreich als Default, sonst Mittelpunkt der Freunde
    double lat = 48.3069;
    double lng = 14.2858;
    if (friends.isNotEmpty) {
      lat = friends.map((f) => f.lat).reduce((a, b) => a + b) / friends.length;
      lng = friends.map((f) => f.lng).reduce((a, b) => a + b) / friends.length;
    }

    // MKCameraZoomRange ist NICHT const (Build-Fehler sonst)
    final zoomRange = MKCameraZoomRange(
      minCenterCoordinateDistance: 400,
      maxCenterCoordinateDistance: 120000,
    );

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
              distance: friends.length <= 1 ? 3500 : 8000,
            ),
            preferredConfiguration: const MKStandardMapConfiguration(
              elevationStyle: MKMapElevationStyle.realistic,
              emphasisStyle: MKMapEmphasisStyle.defaultStyle,
            ),
            annotations: annotations,
            isRotateEnabled: true,
            isPitchEnabled: false,
            showsCompass: true,
            showsScale: true,
            // Apple MapKit – eigener Standort (kein API-Key)
            showsUserLocation: true,
            showsUserTrackingButton: true,
            userTrackingMode: MKUserTrackingMode.none,
            cameraZoomRange: zoomRange,
          ),
        ),
        Positioned(
          top: 12,
          left: 12,
          child: _badge('APPLE MAPS · ${friends.length}'),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: GestureDetector(
            onTap: () => setState(() => _forceFallback = true),
            child: _badge('KARTE'),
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
        for (var i = 0; i < friends.length; i++) _pin(friends[i], i, w, h),
        Positioned(
          top: 12,
          left: 12,
          child: _badge('KARTE · ${friends.length} FREUNDE'),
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
    final size = selected ? 44.0 : 36.0;
    return Positioned(
      left: (p.dx * w - size / 2).clamp(0.0, math.max(0.0, w - size)),
      top: (p.dy * h - size - 6).clamp(0.0, math.max(0.0, h - size - 8)),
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
                border: Border.all(color: Colors.white, width: 2.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  f.initials,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: selected ? 14 : 12,
                  ),
                ),
              ),
            ),
            CustomPaint(
              size: const Size(10, 6),
              painter: _PinTailPainter(f.color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _badge(String text) {
    return LiquidGlass(
      isDark: true,
      radius: 14,
      blur: 16,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      shadow: false,
      tint: const Color(0xFF34C759),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _friendCard(MapFriend f) {
    return LiquidGlass(
      isDark: widget.isDark,
      radius: 18,
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      tint: f.color,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: f.color,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                f.initials,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  f.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.isDark ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '@${f.handle} · ${f.score}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.isDark ? Colors.white60 : Colors.black54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _selected = null),
            icon: Icon(
              Icons.close_rounded,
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
    return Offset(x.clamp(0.04, 0.96), y.clamp(0.06, 0.94));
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
    final road = isDark ? const Color(0xFF4C525C) : Colors.white;
    final park = isDark ? const Color(0xFF2C4A33) : const Color(0xFFCFE8B7);
    final water = isDark ? const Color(0xFF1D5C8C) : const Color(0xFFA9D3F0);

    canvas.drawRect(Offset.zero & size, Paint()..color = base);

    final cols = 10;
    final rows = 14;
    const gap = 2.0;
    final bw = (size.width - gap * (cols + 1)) / cols;
    final bh = (size.height - gap * (rows + 1)) / rows;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final rect = Rect.fromLTWH(
          gap + c * (bw + gap),
          gap + r * (bh + gap),
          bw,
          bh,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(2)),
          Paint()..color = (r + c) % 3 == 0 ? blockAlt : block,
        );
      }
    }

    void parkRect(double l, double t, double r, double b) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            size.width * l,
            size.height * t,
            size.width * r,
            size.height * b,
          ),
          const Radius.circular(12),
        ),
        Paint()..color = park,
      );
    }

    parkRect(0.18, 0.30, 0.30, 0.42);
    parkRect(0.54, 0.55, 0.70, 0.68);
    parkRect(0.72, 0.17, 0.98, 0.45);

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
        ..color = water
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(12.0, size.width * 0.028)
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(
          size.width * 0.26,
          size.height * 0.33,
          size.width * 0.56,
          size.height * 0.62,
        ),
        const Radius.circular(36),
      ),
      Paint()
        ..color = road
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(6.0, size.width * 0.015),
    );
  }

  @override
  bool shouldRepaint(covariant _ViennaMapPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
