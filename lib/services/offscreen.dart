import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Paints [page] (laid out at [size] logical pixels) into a PNG without
/// showing it on screen. Used to print journal pages that look exactly like
/// the app.
Future<Uint8List> renderWidgetToPng(Widget page, {required Size size, double pixelRatio = 3}) async {
  final view = WidgetsBinding.instance.platformDispatcher.views.first;

  Future<RenderRepaintBoundary> paintOnce() async {
    final boundary = RenderRepaintBoundary();
    final renderView = RenderView(
      view: view,
      child: RenderPositionedBox(alignment: Alignment.topLeft, child: boundary),
      configuration: ViewConfiguration(logicalConstraints: BoxConstraints.tight(size), devicePixelRatio: 1),
    );
    final pipeline = PipelineOwner()..rootNode = renderView;
    renderView.prepareInitialFrame();
    final buildOwner = BuildOwner(focusManager: FocusManager());
    final root = RenderObjectToWidgetAdapter<RenderBox>(
      container: boundary,
      child: MediaQuery(
        data: MediaQueryData(size: size, devicePixelRatio: pixelRatio, disableAnimations: true),
        child: SizedBox.fromSize(size: size, child: page),
      ),
    ).attachToRenderTree(buildOwner);
    buildOwner
      ..buildScope(root)
      ..finalizeTree();
    pipeline
      ..flushLayout()
      ..flushCompositingBits()
      ..flushPaint();
    return boundary;
  }

  // Handwriting fonts are bundled in assets — no network wait needed.
  final boundary = await paintOnce();
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
